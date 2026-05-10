# this program is for termux use
import std/cmdline

proc init() =
  echo "请输入包名"
  var packageName = stdin.readLine()
  echo "请输入sdk版本"
  var sdkVersion = stdin.readLine()

proc build() =
  #os.execv("gradlew build")

  discard

proc help() =
  echo "aarTool init"
  echo "aarTool build"
  echo "aarTool help"

var params = commandLineParams()
if params[0] == "help":
  help()
elif params[0] == "init":
  init()
elif params[0] == "build":
  build()
