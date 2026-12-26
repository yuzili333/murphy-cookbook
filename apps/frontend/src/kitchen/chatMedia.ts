import { useEffect, useState } from 'react';

// The shared site's CSP permits blob: for audio and data: for images.
export function useMediaUrl(blob?: Blob) {
  const [url, setUrl] = useState<string>();
  useEffect(() => {
    if (!blob || blob.type.startsWith('audio/')) {
      const next = blob && URL.createObjectURL(blob);
      setUrl(next);
      return () => {
        if (next) URL.revokeObjectURL(next);
      };
    }
    const reader = new FileReader();
    reader.onload = () => {
      if (typeof reader.result === 'string') setUrl(reader.result);
    };
    reader.readAsDataURL(blob);
    return () => reader.abort();
  }, [blob]);
  return url;
}

let database: Promise<IDBDatabase> | undefined;
async function withMedia(mode: IDBTransactionMode, task: (store: IDBObjectStore) => IDBRequest) {
  database ??= new Promise((resolve, reject) => {
    const request = indexedDB.open('murphy.chat', 1);
    request.onupgradeneeded = () => request.result.createObjectStore('media');
    request.onsuccess = () => resolve(request.result);
    request.onerror = () => reject(request.error);
  });
  const db = await database;
  return new Promise<unknown>((resolve, reject) => {
    const tx = db.transaction('media', mode);
    const request = task(tx.objectStore('media'));
    tx.oncomplete = () => resolve(request.result);
    tx.onabort = () => reject(tx.error);
  });
}
export const writeMedia = (id: string, data: Blob[]) =>
  withMedia('readwrite', (store) => store.put(data, id));
export const readMedia = (id: string) =>
  withMedia('readonly', (store) => store.get(id)) as Promise<Blob[] | undefined>;
export const deleteMedia = (id: string) => withMedia('readwrite', (store) => store.delete(id));
