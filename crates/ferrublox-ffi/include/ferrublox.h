#ifndef FERRUBLOX_H
#define FERRUBLOX_H

#include <stddef.h>
#include <stdint.h>

#ifdef __cplusplus
extern "C" {
#endif

enum {
    FERRUBLOX_ARCH_UNKNOWN = 0,
    FERRUBLOX_ARCH_ARM64 = 1,
    FERRUBLOX_ARCH_X86_64 = 2,
    FERRUBLOX_ARCH_OTHER = 4,
    FERRUBLOX_HEADER_LIMIT = 65536
};

/* Static, NUL-terminated UTF-8. Valid for the library lifetime. Never free. */
const char *ferrublox_version(void);

/* Pass a readable, immutable file prefix for this call. The buffer remains the
 * caller's property. Reads at most FERRUBLOX_HEADER_LIMIT bytes. Returns the
 * OR of declared architectures, or zero for null, unknown, or incomplete input.
 * This result describes the header only. Verify code signatures separately. */
uint32_t ferrublox_architectures(const uint8_t *bytes, size_t len);

/* Validates 1–19 ASCII decimal digits in a borrowed, immutable byte buffer.
 * Returns a place ID in 1..INT64_MAX (inclusive), or zero on invalid input.
 * Leading zeroes count toward the length limit. A null pointer or a length
 * outside that range always returns zero without reading the buffer. */
uint64_t ferrublox_place_id(const uint8_t *bytes, size_t len);

/* Pass an immutable UTF-8 JSON request with at most 16 MiB. The input is
 * borrowed for this call. Returns an owned, NUL-terminated JSON response.
 * Call ferrublox_config_free exactly once for every non-null result. */
char *ferrublox_config_request(const uint8_t *bytes, size_t len);
void ferrublox_config_free(char *response);

/* Portable process metrics. Borrowed UTF-8 request up to 4 MiB. Returns
 * owned JSON, released exactly once with ferrublox_performance_free. */
char *ferrublox_performance_request(const uint8_t *bytes, size_t len);
void ferrublox_performance_free(char *response);

/* Local customization and portable profiles. Borrowed immutable UTF-8 JSON
 * request up to 20 MiB. Release owned JSON with ferrublox_customization_free. */
char *ferrublox_customization_request(const uint8_t *bytes, size_t len);
void ferrublox_customization_free(char *response);

/* Local experience library. Borrowed immutable UTF-8 JSON request up to 32 KiB.
 * Release the owned JSON response with ferrublox_library_free. */
char *ferrublox_library_request(const uint8_t *bytes, size_t len);
void ferrublox_library_free(char *response);


#ifdef __cplusplus
}
#endif

#endif
