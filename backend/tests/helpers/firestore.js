// Optimistic transaction fixture: version conflicts rerun callbacks, like
// Firestore. Writes are staged and commit only if every read is still current.
export function createMockFirestore(initial = {}) {
  const documents = new Map();
  const versions = new Map();
  const clone = (value) => value === undefined ? undefined : structuredClone(value);
  for (const [collection, records] of Object.entries(initial)) {
    for (const [id, data] of Object.entries(records)) documents.set(`${collection}/${id}`, clone(data));
  }
  let nextId = 0;
  function write(ref, data, merge = false) {
    documents.set(ref.path, { ...(merge ? documents.get(ref.path) || {} : {}), ...clone(data) });
    versions.set(ref.path, (versions.get(ref.path) || 0) + 1);
  }
  function snapshot(ref, source = documents) {
    const data = clone(source.get(ref.path));
    return { id: ref.id, ref, exists: data !== undefined, data: () => clone(data) };
  }
  function doc(collection, id = `auto_${++nextId}`) {
    return {
      id, path: `${collection}/${id}`,
      async get() { return snapshot(this); },
      async set(data, options = {}) { write(this, data, options.merge); },
      async update(data) { if (!documents.has(this.path)) throw new Error('Document not found'); write(this, data, true); },
      async delete() { documents.delete(this.path); versions.set(this.path, (versions.get(this.path) || 0) + 1); },
    };
  }
  function query(name, filters = [], limit = Infinity) {
    return {
      where(field, operator, value) { if (operator !== '==') throw new Error('Unsupported operator'); return query(name, [...filters, [field, value]], limit); },
      limit(count) { return query(name, filters, count); },
      async get() {
        const docs = [...documents.keys()].filter((key) => key.startsWith(`${name}/`))
          .filter((key) => filters.every(([field, value]) => documents.get(key)[field] === value))
          .slice(0, limit).map((key) => snapshot(doc(name, key.slice(name.length + 1))));
        return { empty: !docs.length, docs };
      },
    };
  }
  return {
    collection(name) {
      return { ...query(name), doc: (id) => doc(name, id), async add(data) { const ref = doc(name); await ref.set(data); return ref; } };
    },
    async runTransaction(callback) {
      for (let attempt = 0; attempt < 20; attempt++) {
        const transactionDocuments = new Map([...documents].map(([key, value]) => [key, clone(value)]));
        const transactionVersions = new Map(versions);
        const reads = new Map();
        const writes = [];
        const transaction = {
          async get(ref) {
            if (writes.length) throw new Error('Read after transaction write');
            const value = snapshot(ref, transactionDocuments);
            reads.set(ref.path, transactionVersions.get(ref.path) || 0);
            await new Promise((resolve) => setImmediate(resolve));
            return value;
          },
          set(ref, data, options = {}) { writes.push(() => write(ref, data, options.merge)); },
          update(ref, data) { writes.push(() => write(ref, data, true)); },
        };
        const result = await callback(transaction);
        if ([...reads].some(([key, version]) => (versions.get(key) || 0) !== version)) continue;
        writes.forEach((commit) => commit());
        return result;
      }
      throw new Error('Transaction contention');
    },
  };
}
