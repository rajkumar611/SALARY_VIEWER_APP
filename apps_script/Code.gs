/**
 * JJ Global app - read-only data link for the app (Android and iPhone).
 *
 * This script runs in YOUR Google account. It reads the Excel files in the
 * "MOBILE APP - J.J GLOBAL" folder in Google Drive and sends them to the app.
 * It never changes them. That folder has one folder per company:
 *   JJ ENTERPRISES, ROYAL ENTERPRISES
 * and each company folder has six sub folders, with the same names as the
 * app's menu:
 *   WEEKLY PAYSLIP, SALES, PURCHASE, PRODUCT, MONTHLY PAYSLIP, LEDGER DETAILS
 * A company or sub folder that doesn't exist yet just shows as empty in the app.
 * The app reads EVERY Excel file in each sub folder, so a new or updated file
 * shows up by itself: just upload it (or edit it) and pull down to refresh in
 * the app. If two files cover the same week or month, the app shows it once
 * and lists a note about it.
 *
 * Fill in the two settings below, then Deploy > New deployment > Web app:
 *   Execute as: Me
 *   Who has access: Anyone
 * (The secret key below is what keeps other people out.)
 * After changing this script, use Deploy > Manage deployments > Edit >
 * Version: New version, so the app keeps the same web app address.
 */

// 1. The Drive folder ID of "MOBILE APP - J.J GLOBAL".
//    Open the folder in Google Drive. The ID is the last part of the address,
//    e.g. https://drive.google.com/drive/folders/THIS_PART
const ROOT_FOLDER_ID = 'PASTE_ROOT_FOLDER_ID_HERE';

// 2. A secret key of your choice: at least 20 letters and numbers, no spaces.
//    You will type the same key into the app once.
const SECRET_KEY = 'PASTE_YOUR_SECRET_KEY_HERE';

// The company folders. Their names must match the folders in Drive.
const COMPANIES = ['JJ ENTERPRISES', 'ROYAL ENTERPRISES'];

// The six sub folders of each company. Their names must match the folders in Drive.
const FOLDERS = ['WEEKLY PAYSLIP', 'SALES', 'PURCHASE', 'PRODUCT', 'MONTHLY PAYSLIP', 'LEDGER DETAILS'];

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
    return reply_({ error: 'The MOBILE APP - J.J GLOBAL folder is not set up in the script yet (ROOT_FOLDER_ID).' });
  }
  if (!p.folder) {
    return reply_({ error: 'Update the app to the latest JJ Global, and update this script too.' });
  }
  if (FOLDERS.indexOf(p.folder) < 0) {
    return reply_({ error: 'Unknown folder "' + p.folder + '".' });
  }
  const company = p.company || COMPANIES[0];
  if (COMPANIES.indexOf(company) < 0) {
    return reply_({ error: 'Unknown company "' + company + '".' });
  }
  try {
    const root = DriveApp.getFolderById(ROOT_FOLDER_ID);
    const out = { company: company, folder: p.folder, year: yearOf_(root), files: [] };
    const c = companyFolder_(root, company);
    const f = c && findFolder_(c, p.folder);
    if (f) {
      out.files = readFolder_(f);
    } else {
      out.missing = 'No "' + p.folder + '" folder in ' + company + ' yet.';
    }
    return reply_(out);
  } catch (err) {
    return reply_({ error: 'Could not read Google Drive: ' + err.message });
  }
}

/** Every Excel file in the folder, newest first. Google Sheets are sent as Excel too. */
function readFolder_(folder) {
  const out = [];
  const it = folder.getFiles();
  while (it.hasNext()) {
    const f = it.next();
    if (f.isTrashed() || f.getName().indexOf('~$') === 0) continue;
    let bytes = null;
    if (isXlsx_(f)) {
      bytes = f.getBlob().getBytes();
    } else if (f.getMimeType() === MimeType.GOOGLE_SHEETS) {
      bytes = sheetAsXlsx_(f.getId());
    }
    if (!bytes) continue;
    out.push({
      name: f.getName(),
      updated: f.getLastUpdated().toISOString(),
      data: Utilities.base64Encode(bytes)
    });
  }
  out.sort(function (a, b) { return a.updated < b.updated ? 1 : -1; });
  return out;
}

function sheetAsXlsx_(id) {
  const url = 'https://docs.google.com/spreadsheets/d/' + id + '/export?format=xlsx';
  const r = UrlFetchApp.fetch(url, {
    headers: { Authorization: 'Bearer ' + ScriptApp.getOAuthToken() },
    muteHttpExceptions: true
  });
  return r.getResponseCode() === 200 ? r.getBlob().getBytes() : null;
}

/** The year, from this folder's name or a parent's (e.g. "2026"). */
function yearOf_(folder) {
  let f = folder;
  for (let i = 0; i < 3 && f; i++) {
    const m = /\b(20\d\d)\b/.exec(f.getName());
    if (m) return m[1];
    const parents = f.getParents();
    f = parents.hasNext() ? parents.next() : null;
  }
  return '';
}

/** A sub folder by name (capitals and spaces at the ends don't matter), or null. */
function findFolder_(parent, name) {
  const want = name.trim().toUpperCase();
  const it = parent.getFolders();
  while (it.hasNext()) {
    const f = it.next();
    if (f.getName().trim().toUpperCase() === want) return f;
  }
  return null;
}

/**
 * The company's folder. Until a JJ ENTERPRISES folder is made, the six folders
 * sitting directly in the main folder count as JJ Enterprises.
 */
function companyFolder_(root, company) {
  const c = findFolder_(root, company);
  if (c) return c;
  if (company === COMPANIES[0] && findFolder_(root, FOLDERS[1])) return root;
  return null;
}

function isXlsx_(f) {
  return f.getMimeType() === XLSX || /\.xlsx$/i.test(f.getName());
}

function reply_(obj) {
  return ContentService.createTextOutput(JSON.stringify(obj))
    .setMimeType(ContentService.MimeType.JSON);
}

/** Run this once from the editor to check your settings and grant access. */
function testSetup() {
  const root = DriveApp.getFolderById(ROOT_FOLDER_ID);
  Logger.log('OK: folder "' + root.getName() + '", year "' + yearOf_(root) + '"');
  COMPANIES.forEach(function (company) {
    const c = companyFolder_(root, company);
    if (!c) {
      Logger.log('-- ' + company + ': no folder yet (the app shows it as empty)');
      return;
    }
    Logger.log('== ' + company + (c === root ? ' (the six folders are still directly in "' +
      root.getName() + '")' : ''));
    FOLDERS.forEach(function (name) {
      const f = findFolder_(c, name);
      if (!f) {
        Logger.log('   ' + name + ': no folder yet');
        return;
      }
      const files = readFolder_(f);
      Logger.log('   ' + name + ': ' + files.length + ' Excel file(s): ' +
        files.map(function (x) { return x.name; }).join(', '));
    });
  });
}
