/**
 * Wrapper aman untuk persistensi LocalStorage dengan validasi versi skema.
 */

export const STORAGE_KEY = 'keman_archery_tracker_v1';

export function loadEntries() {
  try {
    const raw = globalThis.localStorage?.getItem(STORAGE_KEY);
    if (!raw) {
      return [];
    }
    const parsed = JSON.parse(raw);
    if (Array.isArray(parsed)) {
      return parsed;
    }
    if (parsed && Array.isArray(parsed.entries)) {
      return parsed.entries;
    }
    return [];
  } catch {
    return [];
  }
}

export function saveEntries(entries) {
  try {
    const payload = {
      schemaVersion: 1,
      updatedAt: new Date().toISOString(),
      entries,
    };
    globalThis.localStorage?.setItem(STORAGE_KEY, JSON.stringify(payload));
    return { ok: true };
  } catch (error) {
    return {
      ok: false,
      error: error instanceof Error ? error.message : 'Gagal menyimpan ke LocalStorage.',
    };
  }
}

export function clearEntriesForDate(entries, targetDateWib) {
  return entries.filter((entry) => entry.dateWib !== targetDateWib);
}
