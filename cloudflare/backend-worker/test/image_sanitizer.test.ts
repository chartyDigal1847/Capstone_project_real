import { describe, expect, it } from "vitest";
import { stripImageMetadata, IMAGE_FORMATS, MAX_IMAGE_BYTES } from "../src/image_sanitizer.js";

function pngChunk(type: string, data: Uint8Array): Uint8Array {
  const length = new Uint8Array(4);
  new DataView(length.buffer).setUint32(0, data.length, false);
  const crc = new Uint8Array(4); // CRC zero is accepted by the sanitizer
  return concat([length, enc(type), data, crc]);
}

function webpChunk(type: string, data: Uint8Array): Uint8Array {
  const size = new Uint8Array(4);
  new DataView(size.buffer).setUint32(0, data.length, true);
  const pad = data.length % 2 ? new Uint8Array(1) : new Uint8Array(0);
  return concat([enc(type), size, data, pad]);
}

function enc(s: string): Uint8Array { return new TextEncoder().encode(s); }
function concat(chunks: Uint8Array[]): Uint8Array {
  const out = new Uint8Array(chunks.reduce((n, c) => n + c.length, 0));
  let offset = 0;
  for (const c of chunks) { out.set(c, offset); offset += c.length; }
  return out;
}

describe("image metadata sanitizer", () => {
  it("strips APP1/EXIF markers from a valid JPEG", () => {
    const exifMarker = new Uint8Array([0xff, 0xe1, 0x00, 0x08, 0x45, 0x58, 0x49, 0x46, 0x00, 0x00]);
    const sos = new Uint8Array([0xff, 0xda, 0x00, 0x02, 0x11, 0x22, 0xff, 0xd9]);
    const jpeg = concat([new Uint8Array([0xff, 0xd8]), exifMarker, sos]);
    const clean = stripImageMetadata(jpeg, "image/jpeg");
    expect(clean).not.toBeNull();
    expect(clean!.includes(0x45) && new TextDecoder().decode(clean!).includes("EXIF")).toBe(false);
    expect(clean![0]).toBe(0xff);
    expect(clean![1]).toBe(0xd8);
  });

  it("strips text metadata chunks from a valid PNG", () => {
    const signature = new Uint8Array([137, 80, 78, 71, 13, 10, 26, 10]);
    const ihdr = pngChunk("IHDR", new Uint8Array(13));
    const text = pngChunk("tEXt", enc("GPS-location"));
    const idat = pngChunk("IDAT", new Uint8Array([1, 2, 3]));
    const iend = pngChunk("IEND", new Uint8Array(0));
    const png = concat([signature, ihdr, text, idat, iend]);
    const clean = stripImageMetadata(png, "image/png");
    expect(clean).not.toBeNull();
    expect(new TextDecoder().decode(clean!).includes("GPS-location")).toBe(false);
    expect(new TextDecoder().decode(clean!).includes("IDAT")).toBe(true);
  });

  it("strips EXIF chunks from a valid WebP", () => {
    const vp8x = webpChunk("VP8X", new Uint8Array([0x2c, 0, 0, 0, 0, 0, 0, 0, 0, 0]));
    const exif = webpChunk("EXIF", enc("GPS"));
    const vp8 = webpChunk("VP8 ", new Uint8Array([1, 2, 3, 4]));
    const webpBody = concat([enc("WEBP"), vp8x, exif, vp8]);
    const riff = new Uint8Array(8); riff.set(enc("RIFF")); new DataView(riff.buffer).setUint32(4, webpBody.length, true);
    const webp = concat([riff, webpBody]);
    const clean = stripImageMetadata(webp, "image/webp");
    expect(clean).not.toBeNull();
    expect(new TextDecoder().decode(clean!).includes("GPS")).toBe(false);
    expect(new TextDecoder().decode(clean!).includes("EXIF")).toBe(false);
    expect(clean![20] & 0x2c).toBe(0);
  });

  it("returns null for malformed or unsupported formats", () => {
    expect(stripImageMetadata(new Uint8Array([1, 2, 3, 4]), "image/jpeg")).toBeNull();
    expect(stripImageMetadata(new Uint8Array([0x78]), "image/gif")).toBeNull();
  });

  it("exports the expected format list and size limit", () => {
    expect(IMAGE_FORMATS.map((f) => f.mime)).toEqual(["image/jpeg", "image/png", "image/webp"]);
    expect(MAX_IMAGE_BYTES).toBe(8 * 1024 * 1024);
  });
});
