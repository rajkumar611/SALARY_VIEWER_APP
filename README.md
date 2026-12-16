# JJ Global

A **view-only** app for Android and iPhone that brings the JJ Excel files in Google Drive
together in one place. You keep the files as `.xlsx` in Drive and keep editing them in Excel
as usual. The app reads them and **can never change them**.

It reads the year folder (`2026`) and its four sub folders:

| Folder | What the app reads |
|---|---|
| `SALES` | one Excel file per month (`NOVEMBER.xlsx`, ...): the Sales Register |
| `PURCHASE` | one Excel file per month: the purchase details |
| `PRODUCT` | one Excel file per month: the Product Report |
| `EXPENSE` | only `JJ DAILY EXP, ATTENDANCE 2026.xlsx`, sheet **LEDGER DETAILS** |

A new month appears in the app as soon as its file is uploaded to the folder. The month
comes from the file name (`DECEMBER.xlsx`), so keep naming files by month.

**What it shows** (pick the month at the top; every tab follows it)
- **Home:** one card per folder for the month: sales and purchase totals with GST, product
  lines and top category, and the locker balance with money in and out. A bar compares
  sales with purchases. Tap a card to open its tab.
- **Sales:** total with GST, taxable value, GST and quantity. Invoices newest first, grouped by
  date, searchable by customer, invoice or ref no. The **Customers** view ranks customer
  codes (GRT, VBC, ...) by amount; tap one to see its invoices. Tap an invoice for every column.
- **Purchase:** total, sub total and GST, bills by date, and the **Suppliers** view. Bills where
  sub total + GST is not the total are marked **Check**, and so are dates Excel can't read.
- **Product:** amount sold and quantity, products grouped by category (biggest first); tap a
  category to open it, or search by product, size or category.
- **Expense:** the LEDGER DETAILS month: locker balance, money in and out, every entry with
  its running balance.
- If an Excel Total row doesn't match the rows above it, the app shows a warning.
- It works offline with the last copy it downloaded. Pull down to refresh.

## How it gets the files (Google Drive, read-only)

```
Excel files in Google Drive  -->  small Google script in YOUR account  -->  app
(2026 folder)                     (read-only Drive access, needs your secret key)
```

The script is in [`apps_script/Code.gs`](apps_script/Code.gs). The app asks it for
`?section=sales`, `purchase` and `product` (all month files of that folder) and
`?file=ledger`. It runs under your Google account with **read-only** Drive permission and only
answers when it gets your secret key.

## One-time setup (about 10 minutes)

### 1. Create or update the Google script
1. On a computer, open <https://script.google.com> while signed in to the Google account
   that has the `2026` folder. Open your existing project (or click **New project**).
2. Delete what's in `Code.gs` and paste in everything from
   [`apps_script/Code.gs`](apps_script/Code.gs).
3. **ROOT_FOLDER_ID:** open the `2026` folder in Google Drive. Copy the last part of the
   address (after `/folders/`) and paste it in place of `PASTE_ROOT_FOLDER_ID_HERE`.
4. **SECRET_KEY:** replace `PASTE_YOUR_SECRET_KEY_HERE` with your key of 20 or more letters
   and numbers (keep the one you already use, if you have one).
5. Click **Save**. Choose `testSetup` in the function menu and click **Run**. If Google asks
   for permission: choose your account, then **Advanced > Go to (project name) > Allow**.
   The log should list the Excel files it found in each folder.
6. Publish it:
   - **Already deployed before?** Click **Deploy > Manage deployments**, click the pencil,
     set **Version: New version**, then **Deploy**. The link stays the same.
   - **First time?** Click **Deploy > New deployment**, click the gear, pick **Web app**, set
     **Execute as: Me** and **Who has access: Anyone**, click **Deploy** and copy the
     **Web app URL** (it ends in `/exec`).

> "Anyone" only means the app can reach the link without a Google sign-in. Without your
> secret key the link returns nothing.

### 2. Install the app on your Android phone
1. On the phone, open
   <https://github.com/rajkumar611/SALARY_VIEWER_APP/releases/latest> (sign in to GitHub),
   and tap the `JJ-Global-N.apk` file to download it.
2. Open the downloaded file. If Android asks, allow **Install unknown apps** for your
   browser, then tap **Install**.
3. Open **JJ Global**. If it asks, paste the **Web app URL** and your **secret key**, and tap
   **Save and connect**.

### 3. iPhone (web app, no App Store needed)
The same app runs in Safari and installs as an icon on the Home Screen.
1. One time, in this repo on GitHub: **Settings > Pages > Build and deployment > Source:
   GitHub Actions**. Then re-run the latest **Build Android APK** run in the **Actions** tab
   (or push any change to `main`).
2. On the iPhone, open <https://rajkumar611.github.io/SALARY_VIEWER_APP/> in **Safari**.
3. Tap **Share** (the square with the arrow), then **Add to Home Screen**, then **Add**.
4. Open **JJ Global** from the Home Screen and enter the same **Web app URL** and
   **secret key** as on Android.

Updates reach the iPhone by themselves: every push to `main` republishes the web app.

### Updating the app
Each change pushed to `main` builds a new APK automatically (the **Actions** tab). Install
the newest one from **Releases** over the old one. Your settings are kept.

### Keep updates installing smoothly (optional, recommended)
Android only installs an update over the old app if both are signed with the same key.
Until you add your own key, each build uses a temporary key, so to update you must
**uninstall the old app first** and type the link and key again. To fix this once:
1. On a computer with Java, run
   `keytool -genkeypair -keystore upload-keystore.jks -alias salary -keyalg RSA -keysize 2048 -validity 10000`
   and choose a password. Keep this file and password safe and private.
2. Convert it to text: `base64 -w0 upload-keystore.jks` (Mac: `base64 -i upload-keystore.jks`;
   Windows PowerShell: `[Convert]::ToBase64String([IO.File]::ReadAllBytes("upload-keystore.jks"))`).
3. In this repo, go to **Settings > Secrets and variables > Actions > New repository secret**
   and add `ANDROID_KEYSTORE_B64` (the text from step 2), `ANDROID_KEYSTORE_PASSWORD`
   and `ANDROID_KEY_ALIAS` (`salary`).
4. Re-run the build in the **Actions** tab, then uninstall the old app once and install the
   new APK. After that, every update installs straight over the old app.

### Next year
Make a `2027` folder with the same four sub folders, put its ID in `ROOT_FOLDER_ID`, and
deploy a new version (**Deploy > Manage deployments > Edit > Version: New version**).

## For developers

Flutter app. `lib/xlsx_reader.dart` is a small read-only .xlsx parser;
`lib/registers.dart` reads the Sales, Purchase and Product files (columns found by header
text); `lib/ledger.dart` reads LEDGER DETAILS; `lib/main.dart` holds the month picker and tabs,
with one `*_screen.dart` per tab.
Test against the real files:
`SALES_XLSX=... PURCHASE_XLSX=... PRODUCT_XLSX=... LEDGER_XLSX=... flutter test`
(add `SHOTS=<flutter root> ... --update-goldens` to write screenshots to `test/shots/`).
iPhone: the same code builds for iOS with `flutter build ipa` on a Mac with an Apple
Developer account.
