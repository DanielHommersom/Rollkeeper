#pragma once
#include "gdextension_interface.h"
// Implemented in bridge.c, called from Swift (any thread): queues an event for GDScript.
void rk_emit(const char *json);
// Implemented in Store.swift, called from GDScript through bridge.c (main thread).
void rk_command(const char *name, const char *argument);
