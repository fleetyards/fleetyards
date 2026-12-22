import { mountWithDefaults } from "@/shared/utils/TestUtils";
import { flushPromises, type VueWrapper } from "@vue/test-utils";
import { afterEach, beforeEach, describe, expect, it, vi } from "vitest";
import { fileTypeMap } from "../types";
import Component from "./index.vue";

const uploadFile = vi.hoisted(() => vi.fn());

vi.mock("@/shared/composables/useDirectUpload", () => ({
  useDirectUpload: () => ({ uploadFile }),
}));

beforeEach(() => {
  uploadFile.mockReset();
  uploadFile.mockImplementation(async (file: File) => ({
    signed_id: `signed-${file.name}`,
  }));
});

let wrapper: VueWrapper | undefined;

afterEach(() => {
  wrapper?.unmount();
  wrapper = undefined;
});

// What a browser on Windows hands over for a .glb: no type at all.
const untyped = (name: string) => new File(["glTF"], name, { type: "" });

const select = async (subject: VueWrapper, files: File[]) => {
  const input = subject.find("input[type='file']");
  Object.defineProperty(input.element, "files", {
    value: files,
    configurable: true,
  });
  await input.trigger("change");
  await flushPromises();
};

describe("DirectUploadUploader", () => {
  it("accepts a holo the browser reported no type for", async () => {
    wrapper = await mountWithDefaults(Component, {
      props: { multiple: true, allowedTypes: fileTypeMap.holo },
    });

    await select(wrapper, [untyped("holo.glb")]);

    expect(wrapper.emitted("files:rejected")?.[0]).toEqual([[]]);
  });

  it("still rejects an untyped file it cannot place", async () => {
    wrapper = await mountWithDefaults(Component, {
      props: { multiple: true, allowedTypes: fileTypeMap.holo },
    });
    const file = untyped("holo.blend");

    await select(wrapper, [file]);

    expect(wrapper.emitted("files:rejected")?.[0]).toEqual([[file]]);
  });

  it("uploads and reports only the files added since the last upload", async () => {
    wrapper = await mountWithDefaults(Component, {
      props: { multiple: true, hideFinished: true },
    });
    const uploader = wrapper.vm as unknown as { upload: () => Promise<void> };

    await select(wrapper, [untyped("one.png"), untyped("two.png")]);
    await uploader.upload();

    await select(wrapper, [untyped("three.png")]);
    await uploader.upload();

    expect(uploadFile.mock.calls.map(([file]) => file.name)).toEqual([
      "one.png",
      "two.png",
      "three.png",
    ]);

    const reported = wrapper
      .emitted<[{ file: File }[]]>("upload:done")
      ?.map(([files]) => files.map(({ file }) => file.name));

    expect(reported).toEqual([["one.png", "two.png"], ["three.png"]]);
  });
});
