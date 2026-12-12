import { createHash } from 'node:crypto';
import { mkdir, writeFile } from 'node:fs/promises';
import path from 'node:path';

export const MAX_DISH_IMAGE_BYTES = 5 * 1024 * 1024;

function imageExtension(data) {
  if (data.length < 12) return null;
  if (data.subarray(0, 8).equals(Buffer.from('89504e470d0a1a0a', 'hex'))) return 'png';
  if (data[0] === 0xff && data[1] === 0xd8 && data[2] === 0xff) return 'jpg';
  if (['GIF87a', 'GIF89a'].includes(data.toString('ascii', 0, 6))) return 'gif';
  if (data.toString('ascii', 0, 4) === 'RIFF' && data.toString('ascii', 8, 12) === 'WEBP') return 'webp';
  return null;
}

export async function uploadDishImage(req, res, next) {
  try {
    const data = req.body;
    const extension = Buffer.isBuffer(data) && imageExtension(data);
    if (!extension || !data.length || data.length > MAX_DISH_IMAGE_BYTES) {
      return res.status(400).json({ success: false, message: 'Choose a JPG, PNG, WebP or GIF image up to 5 MB.' });
    }
    // A content-based name avoids duplicate files on save retries. Never use the supplied filename.
    const filename = `${createHash('sha256').update(data).digest('hex')}.${extension}`;
    const directory = path.join(req.app.locals.imageDirectory, 'uploads');
    await mkdir(directory, { recursive: true });
    await writeFile(path.join(directory, filename), data);
    return res.status(201).json({ data: { url: `/images/uploads/${filename}` } });
  } catch (error) {
    return next(error);
  }
}
