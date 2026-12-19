package com.plugin.allgalleryimages

import kotlin.test.Test
import kotlin.test.assertEquals

class GalleryPermissionTest {
    private fun resolve(
        sdkInt: Int,
        mediaImages: Boolean = false,
        visualUserSelected: Boolean = false,
        externalStorage: Boolean = false,
        requestedBefore: Boolean = false,
    ) = GalleryPermission.resolve(sdkInt, mediaImages, visualUserSelected, externalStorage, requestedBefore)

    @Test
    fun `full access is granted on Android 13 and later`() {
        assertEquals(GalleryPermission.GRANTED, resolve(33, mediaImages = true))
        assertEquals(GalleryPermission.GRANTED, resolve(36, mediaImages = true, visualUserSelected = true))
    }

    @Test
    fun `selected photos access is limited on Android 14 and later`() {
        assertEquals(GalleryPermission.LIMITED, resolve(34, visualUserSelected = true))
        assertEquals(GalleryPermission.LIMITED, resolve(36, visualUserSelected = true, requestedBefore = true))
    }

    @Test
    fun `selected photos permission does not exist before Android 14`() {
        assertEquals(GalleryPermission.NOT_DETERMINED, resolve(33, visualUserSelected = true))
        assertEquals(GalleryPermission.DENIED, resolve(33, visualUserSelected = true, requestedBefore = true))
    }

    @Test
    fun `read access is granted on Android 12 and earlier`() {
        assertEquals(GalleryPermission.GRANTED, resolve(24, externalStorage = true))
        assertEquals(GalleryPermission.GRANTED, resolve(32, externalStorage = true))
    }

    @Test
    fun `no access before the first request is not determined`() {
        assertEquals(GalleryPermission.NOT_DETERMINED, resolve(24))
        assertEquals(GalleryPermission.NOT_DETERMINED, resolve(33))
        assertEquals(GalleryPermission.NOT_DETERMINED, resolve(36))
    }

    @Test
    fun `no access after a request is denied`() {
        assertEquals(GalleryPermission.DENIED, resolve(24, requestedBefore = true))
        assertEquals(GalleryPermission.DENIED, resolve(33, requestedBefore = true))
        assertEquals(GalleryPermission.DENIED, resolve(36, requestedBefore = true))
    }

    @Test
    fun `the wire name matches the Dart enum`() {
        assertEquals("notDetermined", GalleryPermission.NOT_DETERMINED.wireName)
        assertEquals("restricted", GalleryPermission.RESTRICTED.wireName)
        assertEquals("denied", GalleryPermission.DENIED.wireName)
        assertEquals("limited", GalleryPermission.LIMITED.wireName)
        assertEquals("granted", GalleryPermission.GRANTED.wireName)
    }
}

class ImageFilesTest {
    @Test
    fun `the extension comes from the display name`() {
        assertEquals("jpg", ImageFiles.extensionFor("image/jpeg", "IMG_0001.JPG"))
        assertEquals("png", ImageFiles.extensionFor(null, "screenshot.png"))
        assertEquals("heic", ImageFiles.extensionFor("image/heic", "IMG.HEIC"))
        assertEquals("gz", ImageFiles.extensionFor("image/jpeg", "archive.tar.gz"))
    }

    @Test
    fun `the extension falls back to the MIME type`() {
        assertEquals("jpg", ImageFiles.extensionFor("image/jpeg", "IMG_0001"))
        assertEquals("jpg", ImageFiles.extensionFor("image/jpeg", null))
        assertEquals("png", ImageFiles.extensionFor("image/png", "no-extension"))
        assertEquals("webp", ImageFiles.extensionFor("image/webp", null))
        assertEquals("svg", ImageFiles.extensionFor("image/svg+xml", null))
    }

    @Test
    fun `an unknown type falls back to jpg`() {
        assertEquals("jpg", ImageFiles.extensionFor(null, null))
        assertEquals("jpg", ImageFiles.extensionFor("image/", null))
        assertEquals("jpg", ImageFiles.extensionFor("image/jpeg", "photo."))
    }

    @Test
    fun `an unsafe extension is never used`() {
        assertEquals("jpg", ImageFiles.extensionFor("image/jpeg", "photo.a b"))
        assertEquals("jpg", ImageFiles.extensionFor("image/jpeg", "photo.verylongextension"))
        assertEquals("jpg", ImageFiles.extensionFor("image/jpeg", "../etc/passwd"))
    }
}
