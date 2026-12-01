cmake_minimum_required(VERSION 3.22.1)
project(native_crash_handler CXX)

add_library(native_crash_handler SHARED NativeCrashHandler.cpp)
target_compile_features(native_crash_handler PRIVATE cxx_std_17)
