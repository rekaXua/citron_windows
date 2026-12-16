# Portable Windows package: citron.exe starts the bundled Ruby on citron\bin\citron.
# The extension is built for any x86-64 CPU with AVX2 instead of this machine's
# CPU, and it links the GCC and winpthreads runtimes statically, so the package
# needs no MSYS2. The local build in build/citron-native is not changed.
if WINDOWS
  RELEASE_NATIVE = 'build/release-native'
  RELEASE_NAME = 'citron-windows-x64'
  RELEASE_DIR = "build/release/#{RELEASE_NAME}"

  desc "Build the portable Windows package build/release/#{RELEASE_NAME}.zip"
  task windows_release: [:submodule, :shaders, :chat_ui] do
    mingw = File.dirname(RubyInstaller::Runtime.msys2_installation.mingw_bin_path)
    sh 'cmake', '-S', 'ext/citron', '-B', RELEASE_NATIVE, '-DCMAKE_BUILD_TYPE=Release',
       "-DRUBY_HEADER_HINT=#{RbConfig::CONFIG.fetch('rubyhdrdir')}",
       "-DRUBY_ARCH_HEADER_HINT=#{RbConfig::CONFIG.fetch('rubyarchhdrdir')}",
       "-DRUBY_DLEXT=#{RbConfig::CONFIG.fetch('DLEXT')}",
       "-DRUBY_LIBRARY=#{File.join(RbConfig::CONFIG.fetch('libdir'), RbConfig::CONFIG.fetch('LIBRUBY'))}",
       '-DGGML_NATIVE=OFF', '-DGGML_AVX=ON', '-DGGML_AVX2=ON', '-DGGML_FMA=ON', '-DGGML_F16C=ON', '-DGGML_BMI2=ON',
       # FindOpenMP picks libgomp's import library, which -static does not replace.
       '-DCMAKE_MODULE_LINKER_FLAGS=-static', "-DOpenMP_gomp_LIBRARY=#{mingw}/lib/libgomp.a"
    sh 'cmake', '--build', RELEASE_NATIVE, '--parallel', JOBS, '--target', 'citron_native'
    native = "#{RELEASE_NATIVE}/citron_native.#{RbConfig::CONFIG.fetch('DLEXT')}"
    # Windows provides these. Ruby's DLL is in ruby\bin, next to ruby.exe.
    system_dlls = /\A(api-ms-win-.*|kernel32|advapi32|user32|ws2_32|bcrypt|ole32|shell32|pdh|vulkan-1)\.dll\z/
    imports = `objdump -p #{native}`.scan(/DLL Name: (\S+)/).flatten.map(&:downcase)
    missing = imports.grep_v(system_dlls) - [RbConfig::CONFIG.fetch('LIBRUBY_SO').downcase]
    abort "#{native} needs DLLs that the package does not have: #{missing.join(', ')}" unless missing.empty?

    rm_rf RELEASE_DIR
    rm_f "build/release/#{RELEASE_NAME}.zip"
    app = "#{RELEASE_DIR}/citron"
    mkdir_p ["#{app}/build/citron-native", "#{app}/build/citron-ui", "#{RELEASE_DIR}/ruby", "#{RELEASE_DIR}/licenses"]
    cp_r %w[bin lib LICENSE README.md], app
    cp native, "#{app}/build/citron-native"
    Dir['build/{,workspace/}*.{spv,bin}'].each do |file|
      mkdir_p File.dirname("#{app}/#{file}")
      cp file, "#{app}/#{file}"
    end
    ui = ['build/citron-ui/dist', "#{LLAMA_SRC}/ui/apps/chat/dist"].find { |dir| File.file?("#{dir}/index.html") }
    cp_r ui, "#{app}/build/citron-ui/dist"

    # RubyInstaller without its MSYS2 Devkit, headers or uninstaller.
    %w[bin lib ssl LICENSE.txt].each do |entry|
      path = File.join(RbConfig::TOPDIR, entry)
      cp_r path, "#{RELEASE_DIR}/ruby" if File.exist?(path)
    end
    abort 'Install the webrick gem first: gem install webrick' if Dir["#{RELEASE_DIR}/ruby/lib/ruby/gems/*/gems/webrick-*"].empty?

    licenses = "#{mingw}/share/licenses"
    cp "#{LLAMA_SRC}/LICENSE", "#{RELEASE_DIR}/licenses/llama.cpp-LICENSE.txt"
    cp "#{licenses}/libgcc/COPYING3", "#{RELEASE_DIR}/licenses/gcc-COPYING3.txt"
    cp "#{licenses}/libgcc/COPYING.RUNTIME", "#{RELEASE_DIR}/licenses/gcc-COPYING.RUNTIME.txt"
    cp "#{licenses}/winpthreads/COPYING", "#{RELEASE_DIR}/licenses/winpthreads-COPYING.txt"

    sh 'gcc', '-O2', '-Wall', '-municode', '-static', '-o', "#{RELEASE_DIR}/citron.exe", 'ext/windows/launcher.c'
    commit = `git rev-parse --short HEAD`.strip
    readme = File.read('ext/windows/README.txt')
    File.write("#{RELEASE_DIR}/README.txt",
               readme.sub("\n\n", "\n\nBuilt from commit #{commit} with #{RUBY_DESCRIPTION}.\n\n").gsub("\n", "\r\n"))
    # Windows' own tar writes zip archives.
    sh File.join(ENV.fetch('SystemRoot', 'C:/Windows'), 'System32', 'tar.exe'), '-a', '-c', '-f',
       "build/release/#{RELEASE_NAME}.zip", '-C', 'build/release', RELEASE_NAME
  end
end
