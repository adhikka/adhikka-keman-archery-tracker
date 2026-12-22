import {
  DEFAULT_EQUIPMENT,
  createEntryId,
  exportEntriesToSanitizedCsv,
  formatDrawLength,
  getTodayWib,
  importCsvToEntries,
  sanitizeText,
} from './csv-sanitizer.js';
import {
  MAX_PAYLOAD_BYTES,
  cancelActiveInsightRequest,
  isInsightRequestInFlight,
  requestTrackerInsight,
} from './ai-client.js';
import { clearEntriesForDate, loadEntries, saveEntries } from './storage.js';

const numberFmt = new Intl.NumberFormat('id-ID', {
  minimumFractionDigits: 2,
  maximumFractionDigits: 2,
});

const state = {
  entries: loadEntries(),
  filterMode: 'all', // 'today' | '7days' | 'all' | 'date'
  selectedDate: '',
  pendingResetDate: null,
};

const el = {
  todayWibDisplay: document.getElementById('todayWibDisplay'),
  sessionForm: document.getElementById('sessionForm'),
  bowInput: document.getElementById('bowInput'),
  drawLengthInput: document.getElementById('drawLengthInput'),
  techniqueInput: document.getElementById('techniqueInput'),
  dateInput: document.getElementById('dateInput'),
  distanceInput: document.getElementById('distanceInput'),
  arrowCountInput: document.getElementById('arrowCountInput'),
  totalScoreInput: document.getElementById('totalScoreInput'),
  notesInput: document.getElementById('notesInput'),
  notesSanitizeHint: document.getElementById('notesSanitizeHint'),
  liveAverageHint: document.getElementById('liveAverageHint'),
  arrowsMinusBtn: document.getElementById('arrowsMinusBtn'),
  arrowsPlusBtn: document.getElementById('arrowsPlusBtn'),
  resetFormBtn: document.getElementById('resetFormBtn'),

  statSessions: document.getElementById('statSessions'),
  statArrows: document.getElementById('statArrows'),
  statScore: document.getElementById('statScore'),
  statAvg: document.getElementById('statAvg'),

  filterTodayBtn: document.getElementById('filterTodayBtn'),
  filter7DaysBtn: document.getElementById('filter7DaysBtn'),
  filterAllBtn: document.getElementById('filterAllBtn'),
  filterDateInput: document.getElementById('filterDateInput'),

  backupJsonBtn: document.getElementById('backupJsonBtn'),
  exportCsvBtn: document.getElementById('exportCsvBtn'),
  importCsvBtn: document.getElementById('importCsvBtn'),
  importCsvFile: document.getElementById('importCsvFile'),
  loadSampleBtn: document.getElementById('loadSampleBtn'),
  resetDailyBtn: document.getElementById('resetDailyBtn'),

  historyList: document.getElementById('historyList'),
  emptyState: document.getElementById('emptyState'),

  aiFocusInput: document.getElementById('aiFocusInput'),
  requestInsightBtn: document.getElementById('requestInsightBtn'),
  cancelInsightBtn: document.getElementById('cancelInsightBtn'),
  toggleCsvPreviewBtn: document.getElementById('toggleCsvPreviewBtn'),
  payloadSizeBadge: document.getElementById('payloadSizeBadge'),
  csvPreviewWrap: document.getElementById('csvPreviewWrap'),
  csvPreviewCode: document.getElementById('csvPreviewCode'),
  redactedPreviewBadge: document.getElementById('redactedPreviewBadge'),
  aiStatusBox: document.getElementById('aiStatusBox'),
  aiResultBox: document.getElementById('aiResultBox'),
  aiModelMeta: document.getElementById('aiModelMeta'),
  aiRedactedMeta: document.getElementById('aiRedactedMeta'),
  aiResultText: document.getElementById('aiResultText'),

  resetConfirmDialog: document.getElementById('resetConfirmDialog'),
  resetDialogMessage: document.getElementById('resetDialogMessage'),
  cancelResetBtn: document.getElementById('cancelResetBtn'),
  confirmResetBtn: document.getElementById('confirmResetBtn'),

  toastRegion: document.getElementById('toastRegion'),
};

function showToast(message, variant = 'info') {
  const node = document.createElement('div');
  node.className = `toast is-${variant}`;
  node.textContent = message;
  el.toastRegion.appendChild(node);

  setTimeout(() => {
    node.remove();
  }, 3600);
}

function formatBytes(bytes) {
  if (bytes < 1024) {
    return `${bytes} B`;
  }
  return `${(bytes / 1024).toFixed(1)} KB`;
}

function getDateDaysAgoWib(daysAgo) {
  const now = new Date();
  now.setUTCDate(now.getUTCDate() - daysAgo);
  return getTodayWib(now);
}

function getFilteredEntries() {
  const today = getTodayWib();
  const cutoff7 = getDateDaysAgoWib(6);

  return [...state.entries]
    .filter((entry) => {
      if (state.filterMode === 'today') {
        return entry.dateWib === today;
      }
      if (state.filterMode === '7days') {
        return entry.dateWib >= cutoff7 && entry.dateWib <= today;
      }
      if (state.filterMode === 'date' && state.selectedDate) {
        return entry.dateWib === state.selectedDate;
      }
      return true;
    })
    .sort((a, b) => {
      const dateCmp = String(b.dateWib).localeCompare(String(a.dateWib));
      if (dateCmp !== 0) {
        return dateCmp;
      }
      return String(b.createdAt || '').localeCompare(String(a.createdAt || ''));
    });
}

function persistEntries() {
  const result = saveEntries(state.entries);
  if (!result.ok) {
    showToast(`Peringatan penyimpanan: ${result.error}`, 'error');
  }
}

function updateLiveAverage() {
  const arrows = Number.parseInt(el.arrowCountInput.value, 10);
  const score = Number.parseFloat(el.totalScoreInput.value);
  if (!Number.isFinite(arrows) || arrows <= 0 || !Number.isFinite(score) || score < 0) {
    el.liveAverageHint.textContent = 'Rata-rata: -- poin / panah';
    return;
  }
  el.liveAverageHint.textContent = `Rata-rata: ${numberFmt.format(score / arrows)} poin / panah`;
}

function updateNotesSanitizeHint() {
  const report = sanitizeText(el.notesInput.value);
  if (report.redactedCount > 0) {
    el.notesSanitizeHint.hidden = false;
    el.notesSanitizeHint.textContent =
      `Terdeteksi ${report.redactedCount} pola sensitif (${report.categories.join(', ')}) — akan disamarkan otomatis saat ekspor/kirim.`;
  } else {
    el.notesSanitizeHint.hidden = true;
    el.notesSanitizeHint.textContent = '';
  }
}

function updateFilterButtons() {
  el.filterTodayBtn.classList.toggle('is-active', state.filterMode === 'today');
  el.filter7DaysBtn.classList.toggle('is-active', state.filterMode === '7days');
  el.filterAllBtn.classList.toggle('is-active', state.filterMode === 'all');
  el.filterDateInput.value = state.filterMode === 'date' ? state.selectedDate : '';
}

function renderSummary(filtered) {
  const totalSessions = filtered.length;
  const totalArrows = filtered.reduce((acc, e) => acc + Number(e.arrowCount || 0), 0);
  const totalScore = filtered.reduce((acc, e) => acc + Number(e.totalScore || 0), 0);
  const avg = totalArrows > 0 ? totalScore / totalArrows : 0;

  el.statSessions.textContent = String(totalSessions);
  el.statArrows.textContent = String(totalArrows);
  el.statScore.textContent = String(totalScore);
  el.statAvg.textContent = numberFmt.format(avg);
}

function renderHistory(filtered) {
  el.historyList.innerHTML = '';
  el.emptyState.hidden = filtered.length > 0;

  for (const entry of filtered) {
    const item = document.createElement('article');
    item.className = 'session-item';

    const top = document.createElement('div');
    top.className = 'session-top';

    const titleGroup = document.createElement('div');
    titleGroup.className = 'session-title-group';

    const bowEl = document.createElement('div');
    bowEl.className = 'session-bow';
    bowEl.textContent = entry.bow;

    const metaEl = document.createElement('div');
    metaEl.className = 'session-meta';
    const metaParts = [
      entry.dateWib,
      entry.technique,
      `DL ${entry.drawLength}`,
      `${entry.distanceM} m`,
      `${entry.arrowCount} panah`,
    ];
    for (const part of metaParts) {
      const span = document.createElement('span');
      span.textContent = part;
      metaEl.appendChild(span);
    }

    titleGroup.appendChild(bowEl);
    titleGroup.appendChild(metaEl);

    const scoreBlock = document.createElement('div');
    scoreBlock.className = 'session-score-block';

    const scoreVal = document.createElement('div');
    scoreVal.className = 'session-score';
    scoreVal.textContent = `${entry.totalScore} pts`;

    const avgVal = document.createElement('div');
    avgVal.className = 'session-avg';
    const perArrow = Number(entry.arrowCount) > 0
      ? Number(entry.totalScore) / Number(entry.arrowCount)
      : 0;
    avgVal.textContent = `${numberFmt.format(perArrow)} / panah`;

    scoreBlock.appendChild(scoreVal);
    scoreBlock.appendChild(avgVal);

    top.appendChild(titleGroup);
    top.appendChild(scoreBlock);
    item.appendChild(top);

    if (entry.notes) {
      const notesEl = document.createElement('p');
      notesEl.className = 'session-notes';
      notesEl.textContent = entry.notes;
      item.appendChild(notesEl);
    }

    const footer = document.createElement('div');
    footer.className = 'session-footer';

    const idSpan = document.createElement('span');
    idSpan.className = 'session-id';
    idSpan.textContent = entry.id;

    const deleteBtn = document.createElement('button');
    deleteBtn.type = 'button';
    deleteBtn.className = 'icon-btn';
    deleteBtn.textContent = 'Hapus';
    deleteBtn.addEventListener('click', () => {
      state.entries = state.entries.filter((e) => e.id !== entry.id);
      persistEntries();
      render();
      showToast('Sesi dihapus.', 'info');
    });

    footer.appendChild(idSpan);
    footer.appendChild(deleteBtn);
    item.appendChild(footer);

    el.historyList.appendChild(item);
  }
}

function renderCsvPreview(filtered) {
  if (filtered.length === 0) {
    el.payloadSizeBadge.textContent = '0 B / 256 KB';
    el.payloadSizeBadge.classList.remove('is-over');
    el.csvPreviewCode.textContent = '(Tidak ada data sesi pada filter aktif)';
    el.redactedPreviewBadge.textContent = '0 pola disamarkan';
    return { csv: '', redactedCount: 0, byteLength: 0 };
  }

  const report = exportEntriesToSanitizedCsv(filtered);
  const byteLength = new TextEncoder().encode(JSON.stringify({ csv: report.csv })).byteLength;
  el.payloadSizeBadge.textContent = `${formatBytes(byteLength)} / 256 KB`;
  el.payloadSizeBadge.classList.toggle('is-over', byteLength > MAX_PAYLOAD_BYTES);
  el.csvPreviewCode.textContent = report.csv;
  el.redactedPreviewBadge.textContent = `${report.redactedCount} pola disamarkan`;
  return { ...report, byteLength };
}

function render() {
  updateFilterButtons();
  const filtered = getFilteredEntries();
  renderSummary(filtered);
  renderHistory(filtered);
  renderCsvPreview(filtered);
}

function downloadBlob(content, filename, mimeType) {
  const blob = new Blob([content], { type: mimeType });
  const url = URL.createObjectURL(blob);
  const link = document.createElement('a');
  link.href = url;
  link.download = filename;
  document.body.appendChild(link);
  link.click();
  link.remove();
  setTimeout(() => URL.revokeObjectURL(url), 1000);
}

function resetFormToDefaults() {
  el.bowInput.value = DEFAULT_EQUIPMENT.bow;
  el.drawLengthInput.value = DEFAULT_EQUIPMENT.drawLength;
  el.techniqueInput.value = DEFAULT_EQUIPMENT.technique;
  el.dateInput.value = getTodayWib();
  el.distanceInput.value = '18';
  el.arrowCountInput.value = '6';
  el.totalScoreInput.value = '48';
  el.notesInput.value = '';
  updateLiveAverage();
  updateNotesSanitizeHint();
}

function handleSaveSession(event) {
  event.preventDefault();

  const bow = el.bowInput.value.trim();
  const drawLength = formatDrawLength(el.drawLengthInput.value.trim() || DEFAULT_EQUIPMENT.drawLength);
  const technique = el.techniqueInput.value.trim() || DEFAULT_EQUIPMENT.technique;
  const dateWib = el.dateInput.value || getTodayWib();
  const distanceM = Number.parseFloat(el.distanceInput.value);
  const arrowCount = Number.parseInt(el.arrowCountInput.value, 10);
  const totalScore = Number.parseFloat(el.totalScoreInput.value);
  const rawNotes = el.notesInput.value.trim();

  if (!bow) {
    showToast('Nama busur wajib diisi.', 'warning');
    el.bowInput.focus();
    return;
  }
  if (!Number.isFinite(distanceM) || distanceM <= 0) {
    showToast('Jarak harus lebih dari 0 meter.', 'warning');
    el.distanceInput.focus();
    return;
  }
  if (!Number.isFinite(arrowCount) || arrowCount <= 0) {
    showToast('Jumlah anak panah minimal 1.', 'warning');
    el.arrowCountInput.focus();
    return;
  }
  if (!Number.isFinite(totalScore) || totalScore < 0) {
    showToast('Total skor tidak boleh negatif.', 'warning');
    el.totalScoreInput.focus();
    return;
  }

  const sanitizedNotes = sanitizeText(rawNotes);
  const newEntry = {
    id: createEntryId(dateWib),
    dateWib,
    bow: sanitizeText(bow).value,
    drawLength,
    technique,
    distanceM,
    arrowCount,
    totalScore,
    status: 'logged',
    sanitizedFlag: true,
    notes: sanitizedNotes.value,
    createdAt: new Date().toISOString(),
  };

  state.entries.unshift(newEntry);
  persistEntries();
  render();

  el.notesInput.value = '';
  updateNotesSanitizeHint();

  if (sanitizedNotes.redactedCount > 0) {
    showToast(`Sesi disimpan. ${sanitizedNotes.redactedCount} pola sensitif pada catatan otomatis disamarkan.`, 'warning');
  } else {
    showToast('Sesi panahan berhasil disimpan ke LocalStorage.', 'success');
  }
}

function handleBackupJson() {
  if (state.entries.length === 0) {
    showToast('Belum ada data untuk di-backup.', 'warning');
    return;
  }

  const sanitizedEntries = state.entries.map((entry) => ({
    ...entry,
    bow: sanitizeText(entry.bow).value,
    notes: sanitizeText(entry.notes).value,
    sanitizedFlag: true,
  }));

  const payload = {
    schemaVersion: 1,
    module: 'traditional_archery',
    exportedAtWib: getTodayWib(),
    sanitized: true,
    entries: sanitizedEntries,
  };

  const filename = `archery-backup-${getTodayWib()}.json`;
  downloadBlob(JSON.stringify(payload, null, 2), filename, 'application/json;charset=utf-8');
  showToast(`Backup JSON diunduh (${sanitizedEntries.length} sesi).`, 'success');
}

function handleExportCsv() {
  const targetEntries = getFilteredEntries();
  if (targetEntries.length === 0) {
    showToast('Tidak ada data pada filter aktif untuk diekspor.', 'warning');
    return;
  }

  const report = exportEntriesToSanitizedCsv(targetEntries);
  const filename = `archery-log-${getTodayWib()}.csv`;
  downloadBlob(report.csv, filename, 'text/csv;charset=utf-8');

  const suffix = report.redactedCount > 0
    ? ` (${report.redactedCount} pola sensitif disamarkan).`
    : ' (bersih, 0 pola sensitif).';
  showToast(`Export CSV selesai: ${targetEntries.length} sesi${suffix}`, 'success');
}

function mergeImportedEntries(importedEntries) {
  const byId = new Map(state.entries.map((entry) => [entry.id, entry]));
  let added = 0;
  let updated = 0;

  for (const item of importedEntries) {
    if (byId.has(item.id)) {
      updated += 1;
    } else {
      added += 1;
    }
    byId.set(item.id, item);
  }

  state.entries = Array.from(byId.values());
  persistEntries();
  render();
  return { added, updated };
}

async function handleImportCsvFile(event) {
  const file = event.target.files?.[0];
  event.target.value = '';
  if (!file) {
    return;
  }

  try {
    const text = await file.text();
    const { entries, redactedCount } = importCsvToEntries(text);
    const { added, updated } = mergeImportedEntries(entries);
    const maskInfo = redactedCount > 0 ? ` · ${redactedCount} pola disamarkan` : '';
    showToast(`Import CSV berhasil: +${added} baru, ${updated} diperbarui${maskInfo}.`, 'success');
  } catch (error) {
    showToast(error instanceof Error ? error.message : 'Gagal mengimpor file CSV.', 'error');
  }
}

async function handleLoadSampleCsv() {
  try {
    const response = await fetch('/sample-archery-log.csv', { cache: 'no-cache' });
    if (!response.ok) {
      throw new Error('File contoh CSV tidak dapat dimuat.');
    }
    const text = await response.text();
    const { entries } = importCsvToEntries(text);
    const { added, updated } = mergeImportedEntries(entries);
    showToast(`Data contoh dimuat: +${added} sesi baru, ${updated} diperbarui.`, 'success');
  } catch (error) {
    showToast(error instanceof Error ? error.message : 'Gagal memuat contoh CSV.', 'error');
  }
}

function openResetDailyDialog() {
  const targetDate = state.filterMode === 'date' && state.selectedDate
    ? state.selectedDate
    : getTodayWib();
  const count = state.entries.filter((entry) => entry.dateWib === targetDate).length;

  if (count === 0) {
    showToast(`Tidak ada catatan untuk tanggal ${targetDate}.`, 'info');
    return;
  }

  state.pendingResetDate = targetDate;
  el.resetDialogMessage.textContent =
    `Hapus ${count} catatan latihan pada tanggal ${targetDate} (WIB)? Pastikan Anda sudah menyimpan Backup JSON atau Export CSV terlebih dahulu.`;

  if (typeof el.resetConfirmDialog.showModal === 'function') {
    el.resetConfirmDialog.showModal();
  } else if (window.confirm(el.resetDialogMessage.textContent)) {
    confirmResetDaily();
  }
}

function confirmResetDaily() {
  if (!state.pendingResetDate) {
    return;
  }
  const targetDate = state.pendingResetDate;
  const before = state.entries.length;
  state.entries = clearEntriesForDate(state.entries, targetDate);
  const removed = before - state.entries.length;
  state.pendingResetDate = null;
  if (el.resetConfirmDialog.open) {
    el.resetConfirmDialog.close();
  }
  persistEntries();
  render();
  showToast(`Reset harian selesai: ${removed} catatan tanggal ${targetDate} dihapus.`, 'warning');
}

function setAiStatus(message, kind = 'info') {
  if (!message) {
    el.aiStatusBox.hidden = true;
    el.aiStatusBox.textContent = '';
    el.aiStatusBox.className = 'ai-status';
    return;
  }
  el.aiStatusBox.hidden = false;
  el.aiStatusBox.className = `ai-status${kind === 'error' ? ' is-error' : kind === 'loading' ? ' is-loading' : ''}`;
  el.aiStatusBox.textContent = message;
}

async function handleRequestInsight() {
  if (isInsightRequestInFlight()) {
    return;
  }

  const filtered = getFilteredEntries();
  if (filtered.length === 0) {
    setAiStatus('Tidak ada sesi pada filter aktif. Simpan atau muat data contoh terlebih dahulu.', 'error');
    return;
  }

  const report = exportEntriesToSanitizedCsv(filtered);
  el.requestInsightBtn.disabled = true;
  el.requestInsightBtn.textContent = 'Menganalisis...';
  el.cancelInsightBtn.hidden = false;
  el.aiResultBox.hidden = true;
  setAiStatus('Mengirim CSV tersanitasi ke POST /api/tracker-insight...', 'loading');

  try {
    const result = await requestTrackerInsight(
      {
        csv: report.csv,
        focus: el.aiFocusInput.value.trim(),
        dateFilter: state.filterMode === 'date' ? state.selectedDate : state.filterMode,
      },
      { timeoutMs: 15000 },
    );

    setAiStatus('', 'info');
    el.aiModelMeta.textContent = `Model: ${result.model || 'Gemini'}`;
    el.aiRedactedMeta.textContent = `Sanitasi: ${result.redactedCount} pola · ${formatBytes(result.payloadBytes)}`;
    el.aiResultText.textContent = result.insight || 'Tidak ada ringkasan yang dikembalikan.';
    el.aiResultBox.hidden = false;
  } catch (error) {
    setAiStatus(
      error instanceof Error ? error.message : 'Terjadi kesalahan saat meminta insight AI.',
      'error',
    );
  } finally {
    el.requestInsightBtn.disabled = false;
    el.requestInsightBtn.textContent = 'Analisis dengan AI';
    el.cancelInsightBtn.hidden = true;
  }
}

function bindEvents() {
  el.sessionForm.addEventListener('submit', handleSaveSession);
  el.resetFormBtn.addEventListener('click', resetFormToDefaults);

  el.sessionForm.addEventListener('keydown', (event) => {
    if ((event.ctrlKey || event.metaKey) && event.key === 'Enter') {
      event.preventDefault();
      el.sessionForm.requestSubmit();
    }
  });

  document.querySelectorAll('.chip[data-target]').forEach((chip) => {
    chip.addEventListener('click', () => {
      const targetId = chip.getAttribute('data-target');
      const targetInput = document.getElementById(targetId);
      if (targetInput) {
        targetInput.value = chip.getAttribute('data-value') || '';
        updateLiveAverage();
      }
    });
  });

  el.arrowsMinusBtn.addEventListener('click', () => {
    const current = Number.parseInt(el.arrowCountInput.value, 10) || 1;
    el.arrowCountInput.value = String(Math.max(1, current - 1));
    updateLiveAverage();
  });

  el.arrowsPlusBtn.addEventListener('click', () => {
    const current = Number.parseInt(el.arrowCountInput.value, 10) || 0;
    el.arrowCountInput.value = String(Math.min(500, current + 1));
    updateLiveAverage();
  });

  el.arrowCountInput.addEventListener('input', updateLiveAverage);
  el.totalScoreInput.addEventListener('input', updateLiveAverage);
  el.notesInput.addEventListener('input', updateNotesSanitizeHint);

  el.filterTodayBtn.addEventListener('click', () => {
    state.filterMode = 'today';
    render();
  });
  el.filter7DaysBtn.addEventListener('click', () => {
    state.filterMode = '7days';
    render();
  });
  el.filterAllBtn.addEventListener('click', () => {
    state.filterMode = 'all';
    state.selectedDate = '';
    render();
  });
  el.filterDateInput.addEventListener('change', () => {
    if (el.filterDateInput.value) {
      state.filterMode = 'date';
      state.selectedDate = el.filterDateInput.value;
    } else {
      state.filterMode = 'all';
      state.selectedDate = '';
    }
    render();
  });

  el.backupJsonBtn.addEventListener('click', handleBackupJson);
  el.exportCsvBtn.addEventListener('click', handleExportCsv);
  el.importCsvBtn.addEventListener('click', () => el.importCsvFile.click());
  el.importCsvFile.addEventListener('change', handleImportCsvFile);
  el.loadSampleBtn.addEventListener('click', handleLoadSampleCsv);
  el.resetDailyBtn.addEventListener('click', openResetDailyDialog);

  el.cancelResetBtn.addEventListener('click', () => {
    state.pendingResetDate = null;
    if (el.resetConfirmDialog.open) {
      el.resetConfirmDialog.close();
    }
  });
  el.confirmResetBtn.addEventListener('click', confirmResetDaily);

  el.requestInsightBtn.addEventListener('click', handleRequestInsight);
  el.cancelInsightBtn.addEventListener('click', () => {
    cancelActiveInsightRequest();
  });
  el.toggleCsvPreviewBtn.addEventListener('click', () => {
    const nextHidden = !el.csvPreviewWrap.hidden;
    el.csvPreviewWrap.hidden = nextHidden;
    el.toggleCsvPreviewBtn.textContent = nextHidden
      ? 'Pratinjau CSV Tersanitasi'
      : 'Tutup Pratinjau CSV';
  });
}

function init() {
  const todayWib = getTodayWib();
  el.todayWibDisplay.textContent = todayWib;
  el.dateInput.value = todayWib;
  updateLiveAverage();
  updateNotesSanitizeHint();
  bindEvents();
  render();
}

init();
