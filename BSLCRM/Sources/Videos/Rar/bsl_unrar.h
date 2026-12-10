// Ponte em C para a biblioteca UnRAR (BSLCRM/ThirdParty/unrar), usada pela aba Vídeos.
// "UnRAR source code may be used in any software to handle RAR archives without limitations
// free of charge, but cannot be used to develop RAR (WinRAR) compatible archiver and to
// re-create RAR compression algorithm, which is proprietary. Distribution of modified UnRAR
// source code in separate form or as a part of other software is permitted, provided that
// full text of this paragraph, starting from "UnRAR source code" words, is included in
// license, or in documentation if license is not available, and in source code comments
// of resulting package."
#ifndef BSL_UNRAR_H
#define BSL_UNRAR_H

#include <stdint.h>

#ifdef __cplusplus
extern "C" {
#endif

/// Abre o .rar para extrair. Devolve NULL e o código de erro em `error` se falhar.
void *bsl_rar_open(const char *path_utf8, int *error);

/// Lê o próximo item. Devolve 0 (ok), 10 (fim) ou outro código de erro.
/// `name_utf8` recebe o caminho dentro do arquivo (com "/"), `is_dir` 1 para pasta ou atalho (link),
/// `encrypted` 1 se tiver senha.
int bsl_rar_next(void *handle, char *name_utf8, int name_capacity, uint64_t *size, int *is_dir, int *encrypted);

/// Extrai o item lido por último para `dest_utf8` (caminho completo do arquivo).
int bsl_rar_extract(void *handle, const char *dest_utf8);

/// Pula o item lido por último.
int bsl_rar_skip(void *handle);

void bsl_rar_close(void *handle);

#ifdef __cplusplus
}
#endif

#endif
