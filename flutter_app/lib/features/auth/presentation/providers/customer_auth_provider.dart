import 'dart:async';
import 'dart:convert';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/network/dio_client.dart';
import '../../domain/entities/customer_user.dart';

class CustomerAuthState {
  final bool isAuthenticated;
  final CustomerUser? user;
  final bool isLoading;
  final String? errorMessage;
  final String? successMessage;
  final String? devCode;
  final String? unverifiedEmail;

  const CustomerAuthState({
    this.isAuthenticated = false,
    this.user,
    this.isLoading = false,
    this.errorMessage,
    this.successMessage,
    this.devCode,
    this.unverifiedEmail,
  });

  CustomerAuthState copyWith({
    bool? isAuthenticated,
    CustomerUser? user,
    bool? isLoading,
    String? errorMessage,
    String? successMessage,
    String? devCode,
    String? unverifiedEmail,
    bool clearUser = false,
    bool clearDevCode = false,
    bool clearMessages = false,
  }) {
    return CustomerAuthState(
      isAuthenticated: isAuthenticated ?? this.isAuthenticated,
      user: clearUser ? null : (user ?? this.user),
      isLoading: isLoading ?? this.isLoading,
      errorMessage: clearMessages ? null : (errorMessage ?? this.errorMessage),
      successMessage: clearMessages ? null : (successMessage ?? this.successMessage),
      devCode: clearDevCode ? null : (devCode ?? this.devCode),
      unverifiedEmail: unverifiedEmail ?? this.unverifiedEmail,
    );
  }
}

class CustomerAuthNotifier extends Notifier<CustomerAuthState> {
  StreamSubscription<void>? _sessionExpiredSub;

  @override
  CustomerAuthState build() {
    final storage = ref.read(secureStorageServiceProvider);
    _sessionExpiredSub?.cancel();
    _sessionExpiredSub = storage.sessionExpiredStream.listen((_) {
      handleSessionExpired();
    });
    ref.onDispose(() {
      _sessionExpiredSub?.cancel();
    });
    _loadSavedUser();
    return const CustomerAuthState();
  }

  Future<void> handleSessionExpired() async {
    if (!state.isAuthenticated && state.user == null) return;
    final storage = ref.read(secureStorageServiceProvider);
    await storage.clearAuth();
    state = const CustomerAuthState(
      errorMessage: 'សម័យចូលប្រើបានផុតកំណត់ សូមចូលគណនីម្តងទៀត',
    );
  }

  Future<void> _loadSavedUser() async {
    try {
      final storage = ref.read(secureStorageServiceProvider);
      final userJson = await storage.getCustomerUser();
      if (userJson == null || userJson.isEmpty) return;
      final map = jsonDecode(userJson) as Map<String, dynamic>;
      final user = CustomerUser.fromJson(map);
      if (user.token.isEmpty || user.id.isEmpty) {
        await storage.clearAuth();
        return;
      }

      final storedToken = await storage.getAuthToken();
      if (storedToken == null || storedToken.isEmpty) {
        await storage.saveAuthToken(user.token);
      }
      await storage.saveUserId(user.id);

      state = state.copyWith(
        isAuthenticated: true,
        user: user,
      );

      await _syncProfileFromServer(user);
    } on FormatException catch (e) {
      if (kDebugMode) debugPrint('Failed to parse saved customer user: $e');
    } catch (e) {
      if (kDebugMode) debugPrint('Failed to load saved customer user: $e');
    }
  }

  Future<void> _syncProfileFromServer(CustomerUser currentUser) async {
    try {
      final dio = ref.read(dioProvider);
      final response = await dio.get(
        '/auth/customer/me',
        options: Options(
          headers: {'Authorization': 'Bearer ${currentUser.token}'},
        ),
      );
      if (response.statusCode == 200 &&
          response.data is Map &&
          response.data['data'] is Map) {
        final serverMap =
            Map<String, dynamic>.from(response.data['data'] as Map);
        final syncedUser =
            CustomerUser.fromJson(serverMap, token: currentUser.token);
        final storage = ref.read(secureStorageServiceProvider);
        await storage.saveCustomerUser(jsonEncode(syncedUser.toJson()));
        if (state.isAuthenticated && state.user?.id == syncedUser.id) {
          state = state.copyWith(user: syncedUser);
        }
      }
    } on DioException catch (e) {
      if (e.response?.statusCode == 401) {
        await handleSessionExpired();
      }
    } catch (e) {
      if (kDebugMode) debugPrint('Profile sync skipped: $e');
    }
  }

  Future<void> _persistAuthenticatedUser(CustomerUser user) async {
    final storage = ref.read(secureStorageServiceProvider);
    final encodedUser = jsonEncode(user.toJson());
    await Future.wait([
      storage.saveAuthToken(user.token),
      storage.saveUserId(user.id),
      storage.saveCustomerUser(encodedUser),
    ]);
  }

  void clearMessages() {
    state = state.copyWith(clearMessages: true);
  }

  void setUnverifiedEmail(String email, {String? devCode}) {
    state = state.copyWith(
      unverifiedEmail: email,
      devCode: devCode,
    );
  }

  // 1. Customer Login
  Future<bool> login(String email, String password) async {
    state = state.copyWith(isLoading: true, clearMessages: true);

    try {
      final dio = ref.read(dioProvider);
      final response = await dio.post(
        '/auth/customer/login',
        data: {
          'email': email.trim(),
          'password': password.trim(),
        },
      );

      final data = response.data;
      if (response.statusCode == 200 && data['success'] == true) {
        final userData = data['data'] as Map<String, dynamic>;
        final user = CustomerUser.fromJson(userData);
        await _persistAuthenticatedUser(user);

        state = state.copyWith(
          isAuthenticated: true,
          user: user,
          isLoading: false,
          successMessage: 'ចូលប្រើប្រាស់ដោយជោគជ័យ',
          clearDevCode: true,
        );
        return true;
      }

      state = state.copyWith(
        isLoading: false,
        errorMessage: data['message']?.toString() ?? 'អុីមែល ឬពាក្យសម្ងាត់មិនត្រឹមត្រូវ',
      );
      return false;
    } on DioException catch (e) {
      final respData = e.response?.data;
      if (respData is Map<String, dynamic>) {
        if (respData['requireVerification'] == true ||
            (respData['message']?.toString().toLowerCase().contains('not verified') ?? false)) {
          state = state.copyWith(
            isLoading: false,
            unverifiedEmail: email.trim(),
            devCode: respData['devCode']?.toString(),
            errorMessage: 'គណនីមិនទាន់បានផ្ទៀងផ្ទាត់ទេ។ សូមបញ្ចូលលេខកូដសម្ងាត់ ៦ ខ្ទង់',
          );
          return false;
        }
        state = state.copyWith(
          isLoading: false,
          errorMessage: respData['message']?.toString() ?? 'អុីមែល ឬពាក្យសម្ងាត់មិនត្រឹមត្រូវ',
        );
        return false;
      }

      state = state.copyWith(
        isLoading: false,
        errorMessage: 'មិនអាចភ្ជាប់ទៅកាន់ម៉ាស៊ីនបម្រើបានទេ',
      );
      return false;
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        errorMessage: e.toString(),
      );
      return false;
    }
  }

  // 2. Customer Register
  Future<bool> register({
    required String name,
    required String email,
    required String password,
    String phone = '',
    String address = '',
  }) async {
    state = state.copyWith(isLoading: true, clearMessages: true);

    try {
      final dio = ref.read(dioProvider);
      final response = await dio.post(
        '/auth/customer/register',
        data: {
          'name': name.trim(),
          'email': email.trim(),
          'password': password.trim(),
          'phone': phone.trim(),
          'address': address.trim(),
        },
      );

      final data = response.data;
      if (response.statusCode == 200 || response.statusCode == 201) {
        final returnedDevCode = data['devCode']?.toString();
        state = state.copyWith(
          isLoading: false,
          unverifiedEmail: email.trim(),
          devCode: returnedDevCode,
          clearDevCode: returnedDevCode == null || returnedDevCode.isEmpty,
          successMessage: 'លេខកូដសម្ងាត់ ៦ ខ្ទង់ត្រូវបានផ្ញើទៅកាន់អ៊ីមែលរបស់អ្នក',
        );
        return true;
      }

      state = state.copyWith(
        isLoading: false,
        errorMessage: data['message']?.toString() ?? 'ការចុះឈ្មោះមិនបានជោគជ័យ',
      );
      return false;
    } on DioException catch (e) {
      final respData = e.response?.data;
      final msg = respData is Map ? respData['message']?.toString() : null;
      state = state.copyWith(
        isLoading: false,
        errorMessage: msg ?? 'ការចុះឈ្មោះមិនបានជោគជ័យ សូមព្យាយាមម្ដងទៀត',
      );
      return false;
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        errorMessage: e.toString(),
      );
      return false;
    }
  }

  // 3. Customer Verify OTP Code
  Future<bool> verifyCode(String email, String code) async {
    state = state.copyWith(isLoading: true, clearMessages: true);

    try {
      final dio = ref.read(dioProvider);
      final response = await dio.post(
        '/auth/customer/verify',
        data: {
          'email': email.trim(),
          'code': code.trim(),
        },
      );

      final data = response.data;
      if (response.statusCode == 200 && data['success'] == true) {
        final userData = data['data'] as Map<String, dynamic>;
        final user = CustomerUser.fromJson(userData);
        await _persistAuthenticatedUser(user);

        state = state.copyWith(
          isAuthenticated: true,
          user: user,
          isLoading: false,
          successMessage: 'គណនីត្រូវបានផ្ទៀងផ្ទាត់ដោយជោគជ័យ!',
          clearDevCode: true,
        );
        return true;
      }

      state = state.copyWith(
        isLoading: false,
        errorMessage: data['message']?.toString() ?? 'លេខកូដសម្ងាត់មិនត្រឹមត្រូវ ឬផុតកំណត់',
      );
      return false;
    } on DioException catch (e) {
      final respData = e.response?.data;
      final msg = respData is Map ? respData['message']?.toString() : null;
      state = state.copyWith(
        isLoading: false,
        errorMessage: msg ?? 'លេខកូដសម្ងាត់មិនត្រឹមត្រូវ ឬផុតកំណត់ហើយ',
      );
      return false;
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        errorMessage: e.toString(),
      );
      return false;
    }
  }

  // 4. Customer Resend OTP Code
  Future<bool> resendCode(String email) async {
    state = state.copyWith(isLoading: true, clearMessages: true);

    try {
      final dio = ref.read(dioProvider);
      final response = await dio.post(
        '/auth/customer/resend',
        data: {'email': email.trim()},
      );

      final data = response.data;
      final returnedDevCode = data['devCode']?.toString();
      state = state.copyWith(
        isLoading: false,
        devCode: returnedDevCode,
        clearDevCode: returnedDevCode == null || returnedDevCode.isEmpty,
        successMessage: 'លេខកូដថ្មីត្រូវបានផ្ញើទៅកាន់អ៊ីមែលរបស់អ្នក',
      );
      return true;
    } on DioException catch (e) {
      final respData = e.response?.data;
      final msg = respData is Map ? respData['message']?.toString() : null;
      state = state.copyWith(
        isLoading: false,
        errorMessage: msg ?? 'មិនអាចផ្ញើលេខកូដឡើងវិញបានទេ',
      );
      return false;
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        errorMessage: e.toString(),
      );
      return false;
    }
  }

  // 5. Update Customer Phone & Delivery Address (Profile)
  Future<bool> updateContactInfo({
    required String phone,
    required String address,
  }) async {
    final currentUser = state.user;
    if (currentUser == null || currentUser.token.isEmpty) {
      await handleSessionExpired();
      return false;
    }

    final cleanPhone = phone.trim();
    final cleanAddress = address.trim();

    try {
      final storage = ref.read(secureStorageServiceProvider);
      final storedToken = await storage.getAuthToken();
      if (storedToken == null || storedToken.isEmpty) {
        await storage.saveAuthToken(currentUser.token);
      }

      final dio = ref.read(dioProvider);
      final response = await dio.put(
        '/auth/customer/profile',
        data: {
          'phone': cleanPhone,
          'address': cleanAddress,
        },
        options: Options(
          headers: {'Authorization': 'Bearer ${currentUser.token}'},
        ),
      );

      CustomerUser updatedUser = currentUser.copyWith(
        phone: cleanPhone,
        address: cleanAddress,
      );
      if (response.data is Map && response.data['data'] is Map) {
        final serverMap =
            Map<String, dynamic>.from(response.data['data'] as Map);
        updatedUser =
            CustomerUser.fromJson(serverMap, token: currentUser.token);
      }

      await storage.saveCustomerUser(jsonEncode(updatedUser.toJson()));

      state = state.copyWith(
        user: updatedUser,
        clearMessages: true,
        successMessage: 'បានរក្សាទុកលេខទូរស័ព្ទ និងអាសយដ្ឋានដោយជោគជ័យ!',
      );
      return true;
    } on DioException catch (e) {
      if (e.response?.statusCode == 401) {
        await handleSessionExpired();
        return false;
      }
      final msg = e.response?.data is Map
          ? e.response?.data['message']?.toString()
          : null;
      state = state.copyWith(
        errorMessage:
            msg ?? 'មិនអាចរក្សាទុកព័ត៌មានទៅ Firebase បានទេ សូមពិនិត្យម៉ាស៊ីនបម្រើ',
      );
      return false;
    } catch (e) {
      if (kDebugMode) debugPrint('Failed to update contact info: $e');
      state = state.copyWith(
        errorMessage: 'មិនអាចរក្សាទុកព័ត៌មានបានទេ សូមព្យាយាមម្តងទៀត',
      );
      return false;
    }
  }

  // 5b. Update Customer Profile Avatar (base64 data URI or URL persisted in Firestore)
  Future<bool> updateAvatar(String avatarDataUri) async {
    final currentUser = state.user;
    if (currentUser == null || currentUser.token.isEmpty) {
      await handleSessionExpired();
      return false;
    }

    try {
      final storage = ref.read(secureStorageServiceProvider);
      final storedToken = await storage.getAuthToken();
      if (storedToken == null || storedToken.isEmpty) {
        await storage.saveAuthToken(currentUser.token);
      }

      final dio = ref.read(dioProvider);
      final response = await dio.put(
        '/auth/customer/profile',
        data: {'avatar': avatarDataUri},
        options: Options(
          headers: {'Authorization': 'Bearer ${currentUser.token}'},
        ),
      );

      final resData = response.data;
      final serverAvatar = (resData is Map && resData['data'] is Map)
          ? resData['data']['avatar']?.toString() ?? avatarDataUri
          : avatarDataUri;

      final updatedUser = currentUser.copyWith(avatar: serverAvatar);
      await storage.saveCustomerUser(jsonEncode(updatedUser.toJson()));

      state = state.copyWith(
        user: updatedUser,
        clearMessages: true,
      );
      return true;
    } on DioException catch (e) {
      if (e.response?.statusCode == 401) {
        await handleSessionExpired();
        return false;
      }
      final msg = e.response?.data is Map
          ? e.response?.data['message']?.toString()
          : null;
      state = state.copyWith(
        errorMessage: msg ?? 'មិនអាចផ្ទុករូបភាពប្រវត្តិរូបបានទេ',
      );
      return false;
    } catch (e) {
      if (kDebugMode) debugPrint('Failed to update avatar: $e');
      state = state.copyWith(
        errorMessage: 'មិនអាចផ្ទុករូបភាពប្រវត្តិរូបបានទេ',
      );
      return false;
    }
  }

  // 6. Customer Logout
  Future<void> logout() async {
    final storage = ref.read(secureStorageServiceProvider);
    await storage.clearCustomerUser();
    state = const CustomerAuthState();
  }
}

final customerAuthProvider = NotifierProvider<CustomerAuthNotifier, CustomerAuthState>(() {
  return CustomerAuthNotifier();
});
