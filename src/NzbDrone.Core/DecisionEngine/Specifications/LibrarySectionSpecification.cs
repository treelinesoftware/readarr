using NLog;
using NzbDrone.Core.Books;
using NzbDrone.Core.IndexerSearch.Definitions;
using NzbDrone.Core.Parser.Model;
using NzbDrone.Core.RootFolders;

namespace NzbDrone.Core.DecisionEngine.Specifications
{
    public class LibrarySectionSpecification : IDecisionEngineSpecification
    {
        private readonly IRootFolderService _rootFolderService;
        private readonly Logger _logger;

        public LibrarySectionSpecification(IRootFolderService rootFolderService, Logger logger)
        {
            _rootFolderService = rootFolderService;
            _logger = logger;
        }

        public SpecificationPriority Priority => SpecificationPriority.Default;
        public RejectionType Type => RejectionType.Permanent;

        public virtual Decision IsSatisfiedBy(RemoteBook subject, SearchCriteriaBase searchCriteria)
        {
            var quality = subject.ParsedBookInfo.Quality.Quality;
            var isAudio = LibrarySections.IsAudio(quality);

            if (subject.Author.Section == LibrarySection.Audiobooks && !isAudio)
            {
                _logger.Debug("{0} is not audio, rejecting for audiobook author {1}", quality, subject.Author);
                return Decision.Reject("{0} is not an audiobook", quality);
            }

            if (subject.Author.Section == LibrarySection.Books && isAudio && _rootFolderService.HasSection(LibrarySection.Audiobooks))
            {
                _logger.Debug("{0} is audio, rejecting for book author {1}", quality, subject.Author);
                return Decision.Reject("{0} belongs in the Audiobooks section", quality);
            }

            return Decision.Accept();
        }
    }
}
