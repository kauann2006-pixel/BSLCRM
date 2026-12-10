// Ponte em C para a biblioteca UnRAR. Ver a licença em bsl_unrar.h e ThirdParty/unrar/license.txt.
#include "bsl_unrar.h"
#include "../../../ThirdParty/unrar/rar.hpp"
#include <string>
#include <vector>

namespace {

std::wstring fromUtf8(const char *text) {
  std::wstring out;
  const unsigned char *s = (const unsigned char *)text;
  while (*s) {
    uint32_t c = *s++;
    int extra = 0;
    if (c >= 0xF0) { c &= 0x07; extra = 3; }
    else if (c >= 0xE0) { c &= 0x0F; extra = 2; }
    else if (c >= 0xC0) { c &= 0x1F; extra = 1; }
    for (int i = 0; i < extra && (*s & 0xC0) == 0x80; i++) c = (c << 6) | (*s++ & 0x3F);
    out.push_back((wchar_t)c);
  }
  return out;
}

void toUtf8(const wchar_t *text, char *out, int capacity) {
  int n = 0;
  for (; *text; text++) {
    uint32_t c = (uint32_t)*text;
    char buf[4];
    int len;
    if (c < 0x80) { buf[0] = (char)c; len = 1; }
    else if (c < 0x800) { buf[0] = (char)(0xC0 | (c >> 6)); buf[1] = (char)(0x80 | (c & 0x3F)); len = 2; }
    else if (c < 0x10000) {
      buf[0] = (char)(0xE0 | (c >> 12)); buf[1] = (char)(0x80 | ((c >> 6) & 0x3F));
      buf[2] = (char)(0x80 | (c & 0x3F)); len = 3;
    } else {
      buf[0] = (char)(0xF0 | (c >> 18)); buf[1] = (char)(0x80 | ((c >> 12) & 0x3F));
      buf[2] = (char)(0x80 | ((c >> 6) & 0x3F)); buf[3] = (char)(0x80 | (c & 0x3F)); len = 4;
    }
    if (n + len >= capacity) break;
    for (int i = 0; i < len; i++) out[n++] = buf[i];
  }
  out[n] = 0;
}

}  // namespace

extern "C" void *bsl_rar_open(const char *path_utf8, int *error) {
  std::wstring path = fromUtf8(path_utf8);
  RAROpenArchiveDataEx data;
  memset(&data, 0, sizeof(data));
  data.ArcNameW = (wchar_t *)path.c_str();
  data.OpenMode = RAR_OM_EXTRACT;
  HANDLE handle = RAROpenArchiveEx(&data);
  if (error) *error = (int)data.OpenResult;
  if (data.OpenResult != ERAR_SUCCESS) {
    if (handle) RARCloseArchive(handle);
    return nullptr;
  }
  return handle;
}

extern "C" int bsl_rar_next(void *handle, char *name_utf8, int name_capacity, uint64_t *size, int *is_dir,
                            int *encrypted) {
  RARHeaderDataEx header;
  memset(&header, 0, sizeof(header));
  int result = RARReadHeaderEx((HANDLE)handle, &header);
  if (result != ERAR_SUCCESS) return result;
  toUtf8(header.FileNameW, name_utf8, name_capacity);
  if (size) *size = ((uint64_t)header.UnpSizeHigh << 32) | header.UnpSize;
  // Pastas e atalhos (links) não são gravados: o app só quer os arquivos.
  if (is_dir) *is_dir = ((header.Flags & RHDF_DIRECTORY) || header.RedirType != 0) ? 1 : 0;
  if (encrypted) *encrypted = (header.Flags & RHDF_ENCRYPTED) ? 1 : 0;
  return 0;
}

extern "C" int bsl_rar_extract(void *handle, const char *dest_utf8) {
  std::wstring dest = fromUtf8(dest_utf8);
  return RARProcessFileW((HANDLE)handle, RAR_EXTRACT, nullptr, (wchar_t *)dest.c_str());
}

extern "C" int bsl_rar_skip(void *handle) {
  return RARProcessFileW((HANDLE)handle, RAR_SKIP, nullptr, nullptr);
}

extern "C" void bsl_rar_close(void *handle) {
  if (handle) RARCloseArchive((HANDLE)handle);
}
