#include <bcrypt.h>
#include <commctrl.h>
#include <shlobj.h>
#include <strsafe.h>
static int identify(const WCHAR *path) {
  const char *ids[] = {
      "78ab8bfdf294829dcc804ec9403283bb9ce4e69483ea59812c49ea5934b7ee69",
      "8b936c34c4aa1857425c016e5e304db87419129d3509835fd539ade5ddd4a133"};
  HANDLE file = CreateFileW(path, GENERIC_READ, FILE_SHARE_READ, NULL,
                            OPEN_EXISTING, FILE_ATTRIBUTE_NORMAL, NULL);
  if (file == INVALID_HANDLE_VALUE)
    return -1;
  BCRYPT_ALG_HANDLE alg = NULL;
  BCRYPT_HASH_HANDLE hash = NULL;
  BYTE data[65536], digest[32];
  DWORD count;
  int result = -1;
  if (BCryptOpenAlgorithmProvider(&alg, BCRYPT_SHA256_ALGORITHM, NULL, 0) ||
      BCryptCreateHash(alg, &hash, NULL, 0, NULL, 0, 0))
    goto end;
  do {
    if (!ReadFile(file, data, sizeof(data), &count, NULL) ||
        BCryptHashData(hash, data, count, 0))
      goto end;
  } while (count);
  if (BCryptFinishHash(hash, digest, sizeof(digest), 0))
    goto end;
  char hex[65];
  for (int i = 0; i < 32; i++)
    StringCchPrintfA(&hex[i * 2], 3, "%02x", digest[i]);
  for (int i = 0; i < 2; i++)
    if (!strcmp(ids[i], hex))
      result = i;
end:
  if (hash)
    BCryptDestroyHash(hash);
  if (alg)
    BCryptCloseAlgorithmProvider(alg, 0);
  CloseHandle(file);
  return result;
}
static bool setup(void) {
  WCHAR dest[MAX_PATH], src[MAX_PATH];
  char path[4 * MAX_PATH];
  if (FAILED(SHGetFolderPathW(NULL, CSIDL_LOCAL_APPDATA, NULL,
                              SHGFP_TYPE_CURRENT, dest)) ||
      FAILED(StringCchCatW(dest, MAX_PATH, L"\\Cleanseal Ink")))
    return false;
  if (!CreateDirectoryW(dest, NULL) && GetLastError() != ERROR_ALREADY_EXISTS)
    return false;
  if (FAILED(StringCchCatW(dest, MAX_PATH, L"\\speech.tzf")))
    return false;
  if (GetFileAttributesW(dest) == INVALID_FILE_ATTRIBUTES) {
    if (!guide(true))
      ExitProcess(0);
    TASKDIALOG_BUTTON languages[] = {{101, L"English"},
                                     {102, L"हिन्दी (Hindi)"}};
    TASKDIALOGCONFIG dialog = {
        .cbSize = sizeof(dialog),
        .dwFlags = TDF_ALLOW_DIALOG_CANCELLATION | TDF_USE_COMMAND_LINKS,
        .pszWindowTitle = L"Ink by Cleanseal",
        .pszMainInstruction = L"Which language will you dictate in?",
        .pszContent =
            L"Choose once. Ink works offline and can’t switch "
            L"languages mid-sentence.\n\nComing soon: hinglish-tiny-tdt\nOur "
            L"open-source model for switching between English and Hindi in one "
            L"sentence, with Romanized output. Offline CPU targets: up to 15 "
            L"MiB on disk and under 300 ms to partial text (p95).",
        .cButtons = 2,
        .pButtons = languages,
        .nDefaultButton = 101};
    int choice = 0;
    if (FAILED(TaskDialogIndirect(&dialog, &choice, NULL, NULL)))
      return false;
    if (choice != 101 && choice != 102)
      ExitProcess(0);
    DWORD len = GetModuleFileNameW(NULL, src, MAX_PATH);
    if (!len || len >= MAX_PATH)
      return false;
    WCHAR *slash = wcsrchr(src, L'\\');
    if (!slash)
      return false;
    slash[1] = 0;
    if (FAILED(StringCchCatW(src, MAX_PATH,
                             choice == 101 ? L"Setup\\en.tzf"
                                           : L"Setup\\hi.tzf")) ||
        identify(src) != choice - 101)
      return false;
    WCHAR tmp[MAX_PATH];
    if (FAILED(StringCchPrintfW(tmp, MAX_PATH, L"%s.%lu.tmp", dest,
                                GetCurrentProcessId())) ||
        !CopyFileW(src, tmp, TRUE))
      return false;
    if (identify(tmp) != choice - 101 || !MoveFileW(tmp, dest)) {
      DeleteFileW(tmp);
      return false;
    }
    guide(false);
  }
  int lang = identify(dest);
  return lang >= 0 &&
         WideCharToMultiByte(CP_UTF8, 0, dest, -1, path, sizeof(path), NULL,
                             NULL) &&
         ink_load(path, lang ? "hi" : "en");
}
