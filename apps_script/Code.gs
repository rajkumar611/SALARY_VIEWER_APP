/**
 * Weekly Salary Viewer - read-only data link for the Android app.
 *
 * This script runs in YOUR Google account. It reads one Excel (.xlsx) file
 * from your Google Drive and sends it to the app. It never changes the file.
 *
 * Fill in the two settings below, then Deploy > New deployment > Web app:
 *   Execute as: Me
 *   Who has access: Anyone
 * (The secret key below is what keeps other people out.)
 */

// 1. The Drive file ID of "WEEKLY SAL REPORT 2026.xlsx".
//    Open the file in Google Drive > Share > Copy link. The ID is the long
//    part between /d/ and /view, e.g. https://drive.google.com/file/d/THIS_PART/view
const FILE_ID = 'PASTE_FILE_ID_HERE';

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
  try {
    const file = DriveApp.getFileById(FILE_ID);
    return reply_({
      name: file.getName(),
      updated: file.getLastUpdated().toISOString(),
      data: Utilities.base64Encode(file.getBlob().getBytes())
    });
  } catch (err) {
    return reply_({ error: 'Could not open the Drive file. Check FILE_ID. (' + err.message + ')' });
  }
}

function reply_(obj) {
  return ContentService.createTextOutput(JSON.stringify(obj))
    .setMimeType(ContentService.MimeType.JSON);
}

/** Run this once from the editor to check your settings and grant access. */
function testSetup() {
  const file = DriveApp.getFileById(FILE_ID);
  Logger.log('OK: found "' + file.getName() + '", ' + file.getSize() + ' bytes, updated ' + file.getLastUpdated());
}
