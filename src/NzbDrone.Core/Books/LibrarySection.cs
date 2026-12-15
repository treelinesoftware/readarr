using System;
using System.IO;
using NzbDrone.Common.Extensions;
using NzbDrone.Core.MediaFiles;
using NzbDrone.Core.Qualities;

namespace NzbDrone.Core.Books
{
    public enum LibrarySection
    {
        Books = 0,
        Audiobooks = 1
    }

    /// <summary>
    /// Each library section has its own authors, books, editions and series, even when they describe
    /// the same title. They are kept apart by tagging the metadata provider's ids with the section:
    /// "123" is the entry in Books, "audiobook-123" the one in Audiobooks.
    /// Ids have to be untagged before they are sent to anything outside Readarr.
    /// </summary>
    public static class LibrarySections
    {
        private const string AudiobookPrefix = "audiobook-";

        public static LibrarySection FromForeignId(string foreignId)
        {
            return foreignId != null && foreignId.StartsWith(AudiobookPrefix, StringComparison.Ordinal)
                ? LibrarySection.Audiobooks
                : LibrarySection.Books;
        }

        public static string ToProviderId(string foreignId)
        {
            return FromForeignId(foreignId) == LibrarySection.Audiobooks
                ? foreignId.Substring(AudiobookPrefix.Length)
                : foreignId;
        }

        public static string ToSectionId(string foreignId, LibrarySection section)
        {
            if (foreignId.IsNullOrWhiteSpace())
            {
                return foreignId;
            }

            var providerId = ToProviderId(foreignId);

            return section == LibrarySection.Audiobooks ? AudiobookPrefix + providerId : providerId;
        }

        public static bool IsAudio(Quality quality)
        {
            return quality == Quality.MP3 ||
                   quality == Quality.M4B ||
                   quality == Quality.FLAC ||
                   quality == Quality.UnknownAudio;
        }

        public static bool IsAudio(string path)
        {
            return MediaFileExtensions.AudioExtensions.Contains(Path.GetExtension(path));
        }
    }
}
