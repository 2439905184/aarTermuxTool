# aarTool.nim - 在 Termux 中生成并构建 Android AAR 库工程

import std/cmdline
import std/os
import std/osproc
import std/strutils
import std/strformat

# 去除首尾空白
proc trimLines(s: string): string =
  result = s.strip(leading = false, trailing = true)

# 将包名转换为文件系统路径 (例如 com.example.lib -> com/example/lib)
proc packageToPath(pkg: string): string =
  result = pkg.replace('.', '/')

# 创建目录结构
proc createDirStructure(packageName: string) =
  let srcPath = "src/main/java/" & packageToPath(packageName)
  createDir(srcPath)
  createDir("src/main/resources")
  createDir("src/androidTest/java")
  createDir("src/test/java")

# ========== 模板常量定义（使用 $1, $2 ... 占位符）==========
const manifestTemplate = """<?xml version="1.0" encoding="utf-8"?>
<manifest xmlns:android="http://schemas.android.com/apk/res/android"
    package="$1">

    <application/>

</manifest>
"""

const classTemplate = """package $1;

public class $2 {
    public static String getVersion() {
        return "1.0.0";
    }
}
"""

const buildGradleTemplate = """plugins {{
    id 'com.android.library'
    id 'maven-publish'
}}

android {{
    compileSdk $1

    defaultConfig {{
        minSdk $2
        targetSdk $3
        versionCode 1
        versionName "1.0.0"
        consumerProguardFiles "consumer-rules.pro"
    }}

    buildTypes {{
        release {{
            minifyEnabled false
            proguardFiles getDefaultProguardFile('proguard-android-optimize.txt'), 'proguard-rules.pro'
        }}
    }}
}}

dependencies {{
    implementation 'androidx.annotation:annotation:1.6.0'
}}
"""

const settingsGradleTemplate = """rootProject.name = '$1'
"""

const gradlePropertiesTemplate = """org.gradle.jvmargs=-Xmx1024m
android.useAndroidX=true
"""

# ========== 生成函数 ==========
proc generateManifest(packageName: string, minSdk: int, targetSdk: int) =
  let manifest = manifestTemplate % [packageName]
  writeFile("src/main/AndroidManifest.xml", manifest)

proc generateExampleClass(packageName: string, libName: string) =
  let pkgPath = packageToPath(packageName)
  let className = libName.capitalizeAscii() & "Library"
  let classContent = classTemplate % [packageName, className]
  writeFile(fmt"src/main/java/{pkgPath}/{className}.java", classContent)

proc generateBuildGradle(packageName: string, compileSdk: int, minSdk: int, targetSdk: int, libName: string) =
  # 注意：build.gradle 模板中使用了三个占位符：compileSdk, minSdk, targetSdk
  let content = buildGradleTemplate % [$compileSdk, $minSdk, $targetSdk]
  writeFile("build.gradle", content)

proc generateSettingsGradle(libName: string) =
  let content = settingsGradleTemplate % [libName]
  writeFile("settings.gradle", content)

proc generateGradleProperties() =
  writeFile("gradle.properties", gradlePropertiesTemplate)

# 生成 gradle wrapper (通过调用 gradle wrapper 命令)
proc generateGradleWrapper() =
  if not fileExists("gradlew"):
    echo "正在生成 Gradle Wrapper..."
    let result = execCmd("gradle wrapper")
    if result != 0:
      echo "警告: 自动生成 wrapper 失败，请手动执行 'gradle wrapper'"
    else:
      setFilePermissions("gradlew", {fpUserExec, fpUserWrite, fpUserRead})
      echo "✓ Gradle Wrapper 已生成"

# init 命令: 交互式创建工程
proc init() =
  echo "=== Android Library 工程生成器 ==="
  echo "请输入包名 (如 com.example.mylib):"
  var packageName = stdin.readLine().trimLines()
  while packageName == "":
    echo "包名不能为空，请重新输入:"
    packageName = stdin.readLine().trimLines()

  echo "请输入库名 (如 mylib，将用作目录和类名前缀):"
  var libName = stdin.readLine().trimLines()
  if libName == "":
    libName = "mylib"

  echo "请输入 compileSdk 版本 (例如 34):"
  var compileSdk = stdin.readLine().trimLines()
  if compileSdk == "":
    compileSdk = "34"
  let compileSdkInt = parseInt(compileSdk)

  echo "请输入 minSdk 版本 (例如 21):"
  var minSdk = stdin.readLine().trimLines()
  if minSdk == "":
    minSdk = "21"
  let minSdkInt = parseInt(minSdk)

  echo "请输入 targetSdk 版本 (例如 34):"
  var targetSdk = stdin.readLine().trimLines()
  if targetSdk == "":
    targetSdk = compileSdk
  let targetSdkInt = parseInt(targetSdk)

  let projectDir = libName
  createDir(projectDir)
  setCurrentDir(projectDir)

  echo "正在生成工程结构..."
  createDirStructure(packageName)
  generateManifest(packageName, minSdkInt, targetSdkInt)
  generateExampleClass(packageName, libName)
  generateBuildGradle(packageName, compileSdkInt, minSdkInt, targetSdkInt, libName)
  generateSettingsGradle(libName)
  generateGradleProperties()
  generateGradleWrapper()

  echo fmt"✓ Android Library 工程已创建在目录: {projectDir}"
  echo "\n接下来你可以:"
  echo "  cd {projectDir}"
  echo "  执行 ../aarTool build  来编译 AAR"

# build 命令: 编译 AAR
proc build() =
  if not fileExists("build.gradle"):
    echo "错误: 当前目录不是有效的 Android Gradle 工程 (缺少 build.gradle)"
    return
  if not fileExists("gradlew"):
    echo "警告: 没有找到 gradlew 脚本，尝试使用系统 gradle 命令..."
    let result = execCmd("gradle build")
    if result != 0:
      echo "构建失败，请确保已安装 gradle 或执行 'gradle wrapper'"
    else:
      echo "✓ AAR 已生成在 build/outputs/aar/"
    return
  echo "正在编译 AAR，请稍候..."
  let result = execCmd("./gradlew build")
  if result == 0:
    echo "✓ 编译成功！AAR 文件位于: build/outputs/aar/"
  else:
    echo "编译失败，请检查错误信息"

# help 命令
proc help() =
  echo "aarTool - Android Library 工程生成与构建工具"
  echo "用法:"
  echo "  aarTool init    - 交互式创建一个新的 Android Library 工程"
  echo "  aarTool build   - 在当前目录下编译 AAR (需要已存在 gradle 工程)"
  echo "  aarTool help    - 显示本帮助"

# 主入口
when isMainModule:
  let args = commandLineParams()
  if args.len == 0:
    help()
  else:
    case args[0]
    of "init":
      init()
    of "build":
      build()
    of "help":
      help()
    else:
      echo "未知命令: ", args[0]
      help()
