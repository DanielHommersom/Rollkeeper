// Minimal GDExtension without godot-cpp: one class, RollkeeperNative, with
//   send(command: String, argument: String)   and   poll() -> String
// Events come back through polling, so nothing ever calls into Godot from another thread.
#include "bridge.h"
#include <pthread.h>
#include <stdlib.h>
#include <string.h>

typedef struct { void *data[4]; } Opaque; // Large enough for String and StringName.
typedef struct Event { char *json; struct Event *next; } Event;

static GDExtensionClassLibraryPtr library;
static GDExtensionInterfaceStringNameNewWithLatin1Chars name_new;
static GDExtensionInterfaceStringNewWithUtf8Chars string_new;
static GDExtensionInterfaceStringToUtf8Chars string_to_utf8;
static GDExtensionInterfaceClassdbConstructObject2 construct_object;
static GDExtensionInterfaceObjectSetInstance set_instance;
static GDExtensionInterfaceClassdbRegisterExtensionClass6 register_class;
static GDExtensionInterfaceClassdbUnregisterExtensionClass unregister_class;
static GDExtensionInterfaceClassdbRegisterExtensionClassMethod register_method;
static GDExtensionTypeFromVariantConstructorFunc variant_to_string;
static GDExtensionVariantFromTypeConstructorFunc string_to_variant;
static GDExtensionPtrDestructor destroy_string;
static Opaque class_name, parent_name, empty_name, empty_string;

static pthread_mutex_t lock = PTHREAD_MUTEX_INITIALIZER;
static Event *first, *last;

void rk_emit(const char *json) {
	Event *event = malloc(sizeof(Event));
	event->json = strdup(json);
	event->next = NULL;
	pthread_mutex_lock(&lock);
	if (last) last->next = event; else first = event;
	last = event;
	pthread_mutex_unlock(&lock);
}

static char *copy_utf8(GDExtensionConstStringPtr string) {
	GDExtensionInt length = string_to_utf8(string, NULL, 0);
	char *text = malloc(length + 1);
	string_to_utf8(string, text, length);
	text[length] = 0;
	return text;
}

static void send(GDExtensionConstStringPtr command, GDExtensionConstStringPtr argument) {
	char *c = copy_utf8(command), *a = copy_utf8(argument);
	rk_command(c, a);
	free(c);
	free(a);
}

static void poll(GDExtensionUninitializedStringPtr result) {
	pthread_mutex_lock(&lock);
	Event *event = first;
	if (event) {
		first = event->next;
		if (!first) last = NULL;
	}
	pthread_mutex_unlock(&lock);
	string_new(result, event ? event->json : "");
	if (event) {
		free(event->json);
		free(event);
	}
}

static void send_call(void *data, GDExtensionClassInstancePtr self, const GDExtensionConstVariantPtr *args, GDExtensionInt count, GDExtensionVariantPtr result, GDExtensionCallError *error) {
	if (count != 2) {
		error->error = count < 2 ? GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS : GDEXTENSION_CALL_ERROR_TOO_MANY_ARGUMENTS;
		error->expected = 2;
		return;
	}
	Opaque command, argument;
	variant_to_string(&command, (GDExtensionVariantPtr)args[0]);
	variant_to_string(&argument, (GDExtensionVariantPtr)args[1]);
	send(&command, &argument);
	destroy_string(&command);
	destroy_string(&argument);
	error->error = GDEXTENSION_CALL_OK;
}

static void send_ptrcall(void *data, GDExtensionClassInstancePtr self, const GDExtensionConstTypePtr *args, GDExtensionTypePtr result) {
	send(args[0], args[1]);
}

static void poll_call(void *data, GDExtensionClassInstancePtr self, const GDExtensionConstVariantPtr *args, GDExtensionInt count, GDExtensionVariantPtr result, GDExtensionCallError *error) {
	Opaque string;
	poll(&string);
	string_to_variant(result, &string);
	destroy_string(&string);
	error->error = GDEXTENSION_CALL_OK;
}

static void poll_ptrcall(void *data, GDExtensionClassInstancePtr self, const GDExtensionConstTypePtr *args, GDExtensionTypePtr result) {
	destroy_string(result);
	poll(result);
}

static GDExtensionObjectPtr create_instance(void *userdata, GDExtensionBool notify) {
	GDExtensionObjectPtr object = construct_object(&parent_name);
	set_instance(object, &class_name, malloc(1));
	return object;
}

static void free_instance(void *userdata, GDExtensionClassInstancePtr instance) {
	free(instance);
}

static void initialize(void *userdata, GDExtensionInitializationLevel level) {
	if (level != GDEXTENSION_INITIALIZATION_SCENE) return;
	name_new(&class_name, "RollkeeperNative", 1);
	name_new(&parent_name, "Object", 1);
	name_new(&empty_name, "", 1);
	string_new(&empty_string, "");
	GDExtensionClassCreationInfo6 info = {0};
	info.is_exposed = 1;
	info.create_instance_func = create_instance;
	info.free_instance_func = free_instance;
	register_class(library, &class_name, &parent_name, &info);

	Opaque names[4];
	name_new(&names[0], "send", 1);
	name_new(&names[1], "poll", 1);
	name_new(&names[2], "command", 1);
	name_new(&names[3], "argument", 1);
	GDExtensionPropertyInfo args[2] = {0}, returns = {0};
	for (int i = 0; i < 2; i++) {
		args[i].type = GDEXTENSION_VARIANT_TYPE_STRING;
		args[i].name = &names[2 + i];
		args[i].class_name = &empty_name;
		args[i].hint_string = &empty_string;
		args[i].usage = 6; // PROPERTY_USAGE_DEFAULT
	}
	returns = args[0];
	returns.name = &empty_name;
	GDExtensionClassMethodArgumentMetadata metadata[2] = {0};

	GDExtensionClassMethodInfo method = {0};
	method.name = &names[0];
	method.call_func = send_call;
	method.ptrcall_func = send_ptrcall;
	method.method_flags = GDEXTENSION_METHOD_FLAGS_DEFAULT;
	method.argument_count = 2;
	method.arguments_info = args;
	method.arguments_metadata = metadata;
	register_method(library, &class_name, &method);

	GDExtensionClassMethodInfo getter = {0};
	getter.name = &names[1];
	getter.call_func = poll_call;
	getter.ptrcall_func = poll_ptrcall;
	getter.method_flags = GDEXTENSION_METHOD_FLAGS_DEFAULT;
	getter.has_return_value = 1;
	getter.return_value_info = &returns;
	register_method(library, &class_name, &getter);
}

static void deinitialize(void *userdata, GDExtensionInitializationLevel level) {
	if (level == GDEXTENSION_INITIALIZATION_SCENE) unregister_class(library, &class_name);
}

__attribute__((visibility("default")))
GDExtensionBool rollkeeper_native_init(GDExtensionInterfaceGetProcAddress get, GDExtensionClassLibraryPtr p_library, GDExtensionInitialization *init) {
	library = p_library;
	name_new = (GDExtensionInterfaceStringNameNewWithLatin1Chars)get("string_name_new_with_latin1_chars");
	string_new = (GDExtensionInterfaceStringNewWithUtf8Chars)get("string_new_with_utf8_chars");
	string_to_utf8 = (GDExtensionInterfaceStringToUtf8Chars)get("string_to_utf8_chars");
	construct_object = (GDExtensionInterfaceClassdbConstructObject2)get("classdb_construct_object2");
	set_instance = (GDExtensionInterfaceObjectSetInstance)get("object_set_instance");
	register_class = (GDExtensionInterfaceClassdbRegisterExtensionClass6)get("classdb_register_extension_class6");
	unregister_class = (GDExtensionInterfaceClassdbUnregisterExtensionClass)get("classdb_unregister_extension_class");
	register_method = (GDExtensionInterfaceClassdbRegisterExtensionClassMethod)get("classdb_register_extension_class_method");
	variant_to_string = ((GDExtensionInterfaceGetVariantToTypeConstructor)get("get_variant_to_type_constructor"))(GDEXTENSION_VARIANT_TYPE_STRING);
	string_to_variant = ((GDExtensionInterfaceGetVariantFromTypeConstructor)get("get_variant_from_type_constructor"))(GDEXTENSION_VARIANT_TYPE_STRING);
	destroy_string = ((GDExtensionInterfaceVariantGetPtrDestructor)get("variant_get_ptr_destructor"))(GDEXTENSION_VARIANT_TYPE_STRING);
	if (!register_class || !register_method || !construct_object) return 0;
	init->minimum_initialization_level = GDEXTENSION_INITIALIZATION_SCENE;
	init->initialize = initialize;
	init->deinitialize = deinitialize;
	return 1;
}
