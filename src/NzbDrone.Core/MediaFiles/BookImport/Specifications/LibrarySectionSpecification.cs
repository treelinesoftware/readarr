using NLog;
using NzbDrone.Core.Books;
using NzbDrone.Core.DecisionEngine;
using NzbDrone.Core.Download;
using NzbDrone.Core.Parser.Model;
using NzbDrone.Core.RootFolders;

namespace NzbDrone.Core.MediaFiles.BookImport.Specifications
{
    public class LibrarySectionSpecification : IImportDecisionEngineSpecification<LocalBook>
    {
        private readonly IRootFolderService _rootFolderService;
        private readonly Logger _logger;

        public LibrarySectionSpecification(IRootFolderService rootFolderService, Logger logger)
        {
            _rootFolderService = rootFolderService;
            _logger = logger;
        }

        public Decision IsSatisfiedBy(LocalBook item, DownloadClientItem downloadClientItem)
        {
            if (item.Book == null)
            {
                return Decision.Accept();
            }

            var isAudio = LibrarySections.IsAudio(item.Path);

            if (item.Book.Section == LibrarySection.Audiobooks && !isAudio)
            {
                _logger.Debug("Not importing text file into the Audiobooks section: {0}", item.Path);
                return Decision.Reject("Not an audiobook file");
            }

            // Importing audio over an ebook would replace the ebook. Audio files that are already in a
            // book folder are left alone.
            if (item.Book.Section == LibrarySection.Books &&
                isAudio &&
                !item.ExistingFile &&
                _rootFolderService.HasSection(LibrarySection.Audiobooks))
            {
                _logger.Debug("Not importing audio file into the Books section: {0}", item.Path);
                return Decision.Reject("Audio file belongs in the Audiobooks section");
            }

            return Decision.Accept();
        }
    }
}
