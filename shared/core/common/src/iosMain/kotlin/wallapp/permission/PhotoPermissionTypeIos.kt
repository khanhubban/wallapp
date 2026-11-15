package wallapp.permission

enum class PhotoPermissionTypeIos {
    AddToPhotos,
    FullPhotosLibrary,
    ;

    companion object {
        /**
         * Add-only: saving wallpapers is all the app does with Photos. Full library access
         * showed iOS's "full access" sheet only to file saves in a "StillScenes" album, which
         * isn't worth that prompt (or the App Review question).
         */
        val Default = AddToPhotos
    }
}