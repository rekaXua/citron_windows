Citron for Windows, portable package

Citron (https://github.com/kazuho/citron) runs Qwen4-35B-A3B GGUF models on
the GPU through Vulkan. This package is built from the Windows port at
https://github.com/rekaXua/citron_windows (branch windows) with
"rake windows_release". You do not need Ruby, MSYS2 or a compiler.

Requirements
- Windows 10 or 11, x64.
- A GPU driver with Vulkan 1.3 and VK_KHR_cooperative_matrix, and Resizable
  BAR (Smart Access Memory). See "Windows" in citron\README.md. The port was
  tested only on an AMD Radeon RX 7900 XTX with AMD Adrenalin 26.11.2.
- A CPU with AVX2, FMA and F16C. Images (--mmproj) are encoded on the CPU.
- A model. See "Using Citron" in citron\README.md.

Usage
citron.exe takes the same options as bin\citron in citron\README.md:

  citron.exe --help
  citron.exe --listen --model D:\models\Qwen4-35B-A3B-GSQ-RCO-IQ3_XXS-00001-of-00002.gguf

With --listen, Citron serves an OpenAI-compatible API at
http://127.0.0.1:8080/v1 and a chat UI at http://127.0.0.1:8080/.

Contents
- citron.exe: starts ruby\bin\ruby.exe on citron\bin\citron with the same
  arguments and returns its exit code. Source: ext/windows/launcher.c.
- ruby\: RubyInstaller (x64, UCRT) without its MSYS2 Devkit, with the
  webrick gem.
- citron\: Citron's Ruby code, the native extension, the shaders and the
  chat UI. The extension is built for x86-64 CPUs with AVX2 (GGML_NATIVE=OFF)
  and links the GCC and winpthreads runtimes statically.
- licenses\: licenses of the parts that are not in citron\ or ruby\.

Licenses
- Citron: MIT, citron\LICENSE.
- RubyInstaller and Ruby: ruby\LICENSE.txt. Gems: in their directories under
  ruby\lib\ruby\gems.
- llama.cpp and ggml (linked into the extension): MIT,
  licenses\llama.cpp-LICENSE.txt.
- GCC runtime libraries libgcc, libstdc++ and libgomp (linked statically):
  GPL 3 with the GCC Runtime Library Exception,
  licenses\gcc-COPYING3.txt and licenses\gcc-COPYING.RUNTIME.txt.
- winpthreads (linked statically): licenses\winpthreads-COPYING.txt.
- The chat UI is llama.cpp's web UI, MIT.
