#include <stdint.h>
typedef struct Link Link;
Link *connectBoard(int *status);
void disconnectBoard(Link *link);
int exchangeReport(Link *link, const uint8_t *packet, uint8_t *reply);
int usbID(Link *link, int product);
int inflateConfig(const uint8_t *input, int count, uint8_t *out, int capacity);
