/**
 * JJ Accounts app - read-only data link for the Android app.
 *
 * This script runs in YOUR Google account. It reads two Excel (.xlsx) files
 * from your Google Drive and sends them to the app. It never changes them:
 *   - the weekly salary report (FILE_ID)
 *   - the daily expense file with the LEDGER DETAILS sheet (LEDGER_FILE_ID)
 *
 * Fill in the three settings below, then Deploy > New deployment > Web app:
 *   Execute as: Me
 *   Who has access: Anyone
 * (The secret key below is what keeps other people out.)
 */

// 1. The Drive file ID of "WEEKLY SAL REPORT 2026.xlsx".
//    Open the file in Google Drive > Share > Copy link. The ID is the long
//    part between /d/ and /view, e.g. https://drive.google.com/file/d/THIS_PART/view
const FILE_ID = 'PASTE_FILE_ID_HERE';

// 1b. The Drive file ID of "JJ DAILY EXP, ATTENDANCE 2026.xlsx" (for the Ledger tab).
//     Found the same way as FILE_ID above.
const LEDGER_FILE_ID = 'PASTE_LEDGER_FILE_ID_HERE';

// 2. A secret key of your choice: at least 20 letters and numbers, no spaces.
//    You will type the same key into the app once.
const SECRET_KEY = 'PASTE_YOUR_SECRET_KEY_HERE';

function doGet(e) {
  const key = (e && e.parameter && e.parameter.key) || '';
  if (SECRET_KEY.indexOf('PASTE_') === 0 || SECRET_KEY.length < 20) {
    return reply_({ error: 'The secret key in the script is not set up yet (needs 20+ characters).' });
  }
  if (key !== SECRET_KEY) {
    return reply_({ error: 'Wrong key. Check the key in the app settings.' });
  }
  // ?file=ledger asks for the ledger file; anything else gets the salary file.
  const which = (e && e.parameter && e.parameter.file) || 'salary';
  const id = which === 'ledger' ? LEDGER_FILE_ID : FILE_ID;
  if (id.indexOf('PASTE_') === 0) {
    return reply_({ error: which === 'ledger'
      ? 'The ledger file is not set up in the script yet (LEDGER_FILE_ID).'
      : 'The salary file is not set up in the script yet (FILE_ID).' });
  }
  try {
    const file = DriveApp.getFileById(id);
    return reply_({
      file: which === 'ledger' ? 'ledger' : 'salary',
      name: file.getName(),
      updated: file.getLastUpdated().toISOString(),
      data: Utilities.base64Encode(file.getBlob().getBytes())
    });
  } catch (err) {
    return reply_({ error: 'Could not open the Drive file. Check ' + (which === 'ledger' ? 'LEDGER_FILE_ID' : 'FILE_ID') + '. (' + err.message + ')' });
  }
}

function reply_(obj) {
  return ContentService.createTextOutput(JSON.stringify(obj))
    .setMimeType(ContentService.MimeType.JSON);
}

/** Run this once from the editor to check your settings and grant access. */
function testSetup() {
  [FILE_ID, LEDGER_FILE_ID].forEach(function (id) {
    const file = DriveApp.getFileById(id);
    Logger.log('OK: found "' + file.getName() + '", ' + file.getSize() + ' bytes, updated ' + file.getLastUpdated());
  });
}
