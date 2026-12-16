/**
 * JJ Global app - read-only data link for the Android app.
 *
 * This script runs in YOUR Google account. It reads the Excel (.xlsx) files in
 * your year folder (for example "2026") in Google Drive and sends them to the
 * app. It never changes them. The year folder has four sub folders:
 *   SALES, PURCHASE, PRODUCT  - one Excel file per month (NOVEMBER.xlsx, ...)
 *   EXPENSE                   - the app reads "JJ DAILY EXP, ATTENDANCE ....xlsx"
 *                               (its LEDGER DETAILS sheet)
 * A new month's file is picked up automatically: just upload it to the folder.
 *
 * Fill in the two settings below, then Deploy > New deployment > Web app:
 *   Execute as: Me
 *   Who has access: Anyone
 * (The secret key below is what keeps other people out.)
 */

// 1. The Drive folder ID of the year folder ("2026").
//    Open the folder in Google Drive. The ID is the last part of the address,
//    e.g. https://drive.google.com/drive/folders/THIS_PART
const ROOT_FOLDER_ID = 'PASTE_ROOT_FOLDER_ID_HERE';

// 2. A secret key of your choice: at least 20 letters and numbers, no spaces.
//    You will type the same key into the app once.
const SECRET_KEY = 'PASTE_YOUR_SECRET_KEY_HERE';

// The file in EXPENSE that holds the LEDGER DETAILS sheet: any .xlsx whose
// name contains this text.
const LEDGER_NAME_HAS = 'DAILY EXP';

const SECTIONS = { sales: 'SALES', purchase: 'PURCHASE', product: 'PRODUCT' };
const XLSX = 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet';

function doGet(e) {
  const p = (e && e.parameter) || {};
  if (SECRET_KEY.indexOf('PASTE_') === 0 || SECRET_KEY.length < 20) {
    return reply_({ error: 'The secret key in the script is not set up yet (needs 20+ characters).' });
  }
  if ((p.key || '') !== SECRET_KEY) {
    return reply_({ error: 'Wrong key. Check the key in the app settings.' });
  }
  if (ROOT_FOLDER_ID.indexOf('PASTE_') === 0) {
    return reply_({ error: 'The 2026 folder is not set up in the script yet (ROOT_FOLDER_ID).' });
  }
  try {
    const root = DriveApp.getFolderById(ROOT_FOLDER_ID);
    // ?section=sales|purchase|product : every month file in that folder.
    if (p.section && SECTIONS[p.section]) {
      const folder = subFolder_(root, SECTIONS[p.section]);
      const files = [];
      const it = folder.getFiles();
      while (it.hasNext()) {
        const f = it.next();
        if (!isXlsx_(f)) continue;
        files.push({
          name: f.getName(),
          updated: f.getLastUpdated().toISOString(),
          data: Utilities.base64Encode(f.getBlob().getBytes())
        });
      }
      return reply_({ section: p.section, year: root.getName(), files: files });
    }
    // ?file=ledger : the daily expense file from EXPENSE.
    if (p.file === 'ledger') {
      const f = ledgerFile_(root);
      return reply_({
        file: 'ledger',
        name: f.getName(),
        updated: f.getLastUpdated().toISOString(),
        data: Utilities.base64Encode(f.getBlob().getBytes())
      });
    }
    return reply_({ error: 'Unknown request. Update the app to the latest JJ Global.' });
  } catch (err) {
    return reply_({ error: 'Could not read Google Drive: ' + err.message });
  }
}

function subFolder_(root, name) {
  const it = root.getFoldersByName(name);
  if (!it.hasNext()) throw new Error('No "' + name + '" folder inside "' + root.getName() + '".');
  return it.next();
}

function isXlsx_(f) {
  return f.getMimeType() === XLSX || /\.xlsx$/i.test(f.getName());
}

function ledgerFile_(root) {
  const it = subFolder_(root, 'EXPENSE').getFiles();
  while (it.hasNext()) {
    const f = it.next();
    if (isXlsx_(f) && f.getName().toUpperCase().indexOf(LEDGER_NAME_HAS) >= 0) return f;
  }
  throw new Error('No Excel file with "' + LEDGER_NAME_HAS + '" in its name in the EXPENSE folder.');
}

function reply_(obj) {
  return ContentService.createTextOutput(JSON.stringify(obj))
    .setMimeType(ContentService.MimeType.JSON);
}

/** Run this once from the editor to check your settings and grant access. */
function testSetup() {
  const root = DriveApp.getFolderById(ROOT_FOLDER_ID);
  Logger.log('OK: year folder "' + root.getName() + '"');
  Object.keys(SECTIONS).forEach(function (k) {
    const it = subFolder_(root, SECTIONS[k]).getFiles();
    const names = [];
    while (it.hasNext()) {
      const f = it.next();
      if (isXlsx_(f)) names.push(f.getName());
    }
    Logger.log('OK: ' + SECTIONS[k] + ' has ' + names.length + ' Excel file(s): ' + names.join(', '));
  });
  Logger.log('OK: ledger file "' + ledgerFile_(root).getName() + '"');
}
