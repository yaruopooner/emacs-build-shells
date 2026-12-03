#include <libgccjit.h>

// gccjit-probe.cは、今のlibgccjitがDLLを作るときに、どの補助ツールとリンク用ファイルを使うかを調べるツール。
// libgccjitのAPIで、常に1を返す int sample(void) を組み立て、`sample.dll` にコンパイルします。
// その際、`-v` でアセンブラなどの起動コマンドを、`-Wl,-t` でリンカーが読み込んだ .o や .a のパスを出力させます。
// コンパイルに失敗した場合は、終了ステータスで呼び出し元に伝えます。


int main(void)
{
    gcc_jit_context *ctx = gcc_jit_context_acquire();

    if (!ctx)
    {
        return 1;
    }

    gcc_jit_type *type = gcc_jit_context_get_type(ctx, GCC_JIT_TYPE_INT);
    gcc_jit_function *fn = gcc_jit_context_new_function(ctx, NULL, GCC_JIT_FUNCTION_EXPORTED, type, "sample", 0, NULL, 0);

    gcc_jit_block_end_with_return(gcc_jit_function_new_block(fn, "entry"), NULL, gcc_jit_context_one(ctx, type));
    gcc_jit_context_add_driver_option(ctx, "-v");
    gcc_jit_context_add_driver_option(ctx, "-Wl,-t");
    gcc_jit_context_compile_to_file(ctx, GCC_JIT_OUTPUT_KIND_DYNAMIC_LIBRARY, "sample.dll");

    int failed = gcc_jit_context_get_first_error(ctx) != NULL;
    gcc_jit_context_release(ctx);
    return failed;
}
