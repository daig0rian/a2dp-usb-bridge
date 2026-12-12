/*
 * ALSA filter plugin that passes playback through untouched and keeps a
 * copy of the latest audio in a small ring buffer in shared memory, for
 * the spectrum analyzer (app/spectrum.py).
 *
 *   pcm.tap {
 *       type a2dptap
 *       slave.pcm "hw:0,0"
 *       file "/run/a2dp-tap"
 *   }
 *
 * It sits in the audio path of both mpv and bluealsa-aplay, so it must
 * never be the reason for silence: the writer never waits for a reader,
 * and if the ring cannot be opened (or the sample format is one it does
 * not know) playback simply goes on without a copy.
 */

#include <errno.h>
#include <fcntl.h>
#include <stdint.h>
#include <stdlib.h>
#include <string.h>
#include <sys/mman.h>
#include <unistd.h>

#include <alsa/asoundlib.h>
#include <alsa/pcm_external.h>

/* Layout shared with app/spectrum.py. The ring must be longer than the
 * largest ALSA buffer in use (bluealsa-aplay: 0.5 s), because the reader
 * looks back by the playback delay. */
#define RING_MAGIC  0x50415431u         /* "PAT1" */
#define RING_FRAMES 65536u              /* power of two */

struct ring {
	uint32_t magic;
	uint32_t rate;
	uint32_t frames;
	uint32_t pos;                   /* frames written, wraps at 2^32 */
	int16_t pcm[RING_FRAMES][2];
};

struct tap {
	snd_pcm_extplug_t ext;
	struct ring *ring;              /* NULL: pass-through only */
	int msb;                        /* offset of the top 16 bits in a
					 * sample; < 0: unknown format */
};

static void ring_open(struct tap *tap, const char *path)
{
	void *map;
	int fd = open(path, O_RDWR | O_CREAT | O_CLOEXEC | O_NOFOLLOW, 0600);

	if (fd < 0)
		return;
	if (ftruncate(fd, sizeof(struct ring)) == 0) {
		map = mmap(NULL, sizeof(struct ring), PROT_READ | PROT_WRITE,
			   MAP_SHARED, fd, 0);
		if (map != MAP_FAILED)
			tap->ring = map;
	}
	close(fd);
}

static void ring_write(struct tap *tap, const snd_pcm_channel_area_t *areas,
		       snd_pcm_uframes_t offset, snd_pcm_uframes_t size)
{
	struct ring *ring = tap->ring;
	uint32_t pos = ring->pos;
	const char *src[2];
	size_t step[2];
	snd_pcm_uframes_t i;
	int c;

	if (size > RING_FRAMES) {
		offset += size - RING_FRAMES;
		size = RING_FRAMES;
	}
	for (c = 0; c < 2; c++) {
		/* mono: the same channel on both sides */
		const snd_pcm_channel_area_t *a =
			&areas[c < (int)tap->ext.channels ? c : 0];
		step[c] = a->step / 8;
		src[c] = (const char *)a->addr + a->first / 8 +
			 offset * step[c] + tap->msb;
	}
	for (i = 0; i < size; i++) {
		int16_t *dst = ring->pcm[(pos + i) % RING_FRAMES];

		memcpy(&dst[0], src[0], 2);
		memcpy(&dst[1], src[1], 2);
		src[0] += step[0];
		src[1] += step[1];
	}
	__atomic_store_n(&ring->pos, pos + (uint32_t)size, __ATOMIC_RELEASE);
}

static snd_pcm_sframes_t tap_transfer(snd_pcm_extplug_t *ext,
				      const snd_pcm_channel_area_t *dst_areas,
				      snd_pcm_uframes_t dst_offset,
				      const snd_pcm_channel_area_t *src_areas,
				      snd_pcm_uframes_t src_offset,
				      snd_pcm_uframes_t size)
{
	struct tap *tap = ext->private_data;
	int err = snd_pcm_areas_copy(dst_areas, dst_offset, src_areas,
				     src_offset, ext->channels, size,
				     ext->format);

	if (err < 0)
		return err;
	if (tap->ring && tap->msb >= 0)
		ring_write(tap, src_areas, src_offset, size);
	return size;
}

static int tap_hw_params(snd_pcm_extplug_t *ext, snd_pcm_hw_params_t *params)
{
	struct tap *tap = ext->private_data;

	(void)params;
	switch (ext->format) {
	case SND_PCM_FORMAT_S16_LE:
		tap->msb = 0;
		break;
	case SND_PCM_FORMAT_S24_3LE:
	case SND_PCM_FORMAT_S24_LE:
		tap->msb = 1;
		break;
	case SND_PCM_FORMAT_S32_LE:
		tap->msb = 2;
		break;
	default:
		tap->msb = -1;
	}
	if (tap->ring) {
		tap->ring->rate = ext->rate;
		tap->ring->frames = RING_FRAMES;
		__atomic_store_n(&tap->ring->magic, RING_MAGIC,
				 __ATOMIC_RELEASE);
	}
	return 0;
}

static int tap_close(snd_pcm_extplug_t *ext)
{
	struct tap *tap = ext->private_data;

	if (tap->ring)
		munmap(tap->ring, sizeof(struct ring));
	free(tap);
	return 0;
}

static const snd_pcm_extplug_callback_t tap_callback = {
	.transfer = tap_transfer,
	.hw_params = tap_hw_params,
	.close = tap_close,
};

SND_PCM_PLUGIN_DEFINE_FUNC(a2dptap)
{
	snd_config_iterator_t i, next;
	snd_config_t *slave = NULL;
	const char *file = NULL;
	struct tap *tap;
	int err;

	snd_config_for_each(i, next, conf) {
		snd_config_t *n = snd_config_iterator_entry(i);
		const char *id;

		if (snd_config_get_id(n, &id) < 0)
			continue;
		if (!strcmp(id, "comment") || !strcmp(id, "type") ||
		    !strcmp(id, "hint"))
			continue;
		if (!strcmp(id, "slave")) {
			slave = n;
			continue;
		}
		if (!strcmp(id, "file")) {
			if (snd_config_get_string(n, &file) < 0) {
				SNDERR("a2dptap: file must be a string");
				return -EINVAL;
			}
			continue;
		}
		SNDERR("a2dptap: unknown field %s", id);
		return -EINVAL;
	}
	if (!slave || !file) {
		SNDERR("a2dptap: slave and file are required");
		return -EINVAL;
	}

	tap = calloc(1, sizeof(*tap));
	if (!tap)
		return -ENOMEM;
	tap->ext.version = SND_PCM_EXTPLUG_VERSION;
	tap->ext.name = "a2dp-usb-bridge audio tap";
	tap->ext.callback = &tap_callback;
	tap->ext.private_data = tap;

	/* No parameter constraints: format, channels and rate stay whatever
	 * the player and the sound card agree on. */
	err = snd_pcm_extplug_create(&tap->ext, name, root, slave, stream,
				     mode);
	if (err < 0) {
		free(tap);
		return err;
	}
	if (stream == SND_PCM_STREAM_PLAYBACK)
		ring_open(tap, file);
	*pcmp = tap->ext.pcm;
	return 0;
}

SND_PCM_PLUGIN_SYMBOL(a2dptap);
