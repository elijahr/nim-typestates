# NimScript configuration for nim-typestates
# Adds path to Nim's compiler modules for ast_parser and configures cross-workspace ccache

import std/[os, strutils]

# Resolve Nim compiler source path: prefer the active compiler's own tree so
# compiler/* modules always match the running Nim binary and stdlib.
let nimBin = selfExe()
let nimDir = nimBin.parentDir.parentDir

if dirExists(nimDir / "compiler"):
  switch("path", nimDir)
else:
  # Fallback for installations without bundled compiler sources (e.g. distro packages):
  # match the active compiler version first, then fall back to any installed nim package.
  let versionedPath = gorge("nimble path nim@" & NimVersion & " 2>/dev/null").strip()
  let rawPath =
    if versionedPath.len > 0:
      versionedPath
    else:
      gorge("nimble path nim 2>/dev/null").strip()
  if rawPath.len > 0:
    let nimPkgPath = rawPath.splitLines()[0].strip()
    if nimPkgPath.len > 0 and dirExists(nimPkgPath):
      switch("path", nimPkgPath)

when not defined(windows) and not defined(wasm) and not defined(emscripten):
  let repoRoot = thisDir()
  switch("passC", "-ffile-prefix-map=" & repoRoot & "=/typestates")

  if getEnv("CCACHE_DISABLE") != "1" and getEnv("POLYFORM_NO_CCACHE") != "1":
    for dir in [
      "/opt/homebrew/opt/ccache/libexec", "/usr/local/opt/ccache/libexec",
      "/usr/lib/ccache", "/usr/lib64/ccache", "/usr/lib/ccache/bin",
    ]:
      if dirExists(dir):
        var wrapped = false
        if fileExists(dir / "clang"):
          switch("clang.exe", dir / "clang")
          wrapped = true
        if fileExists(dir / "clang++"):
          switch("clang.cpp.exe", dir / "clang++")
          wrapped = true
        if fileExists(dir / "gcc"):
          switch("gcc.exe", dir / "gcc")
          wrapped = true
        if fileExists(dir / "g++"):
          switch("gcc.cpp.exe", dir / "g++")
          wrapped = true
        if wrapped:
          if getEnv("CCACHE_BASEDIR").len == 0:
            putEnv("CCACHE_BASEDIR", repoRoot)
          if getEnv("CCACHE_NOHASHDIR").len == 0:
            putEnv("CCACHE_NOHASHDIR", "1")
          if getEnv("CCACHE_SLOPPINESS").len == 0:
            putEnv("CCACHE_SLOPPINESS", "pch_defines,locale")
          break
