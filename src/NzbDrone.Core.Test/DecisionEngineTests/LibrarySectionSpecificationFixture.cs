using FluentAssertions;
using NUnit.Framework;
using NzbDrone.Core.Books;
using NzbDrone.Core.DecisionEngine.Specifications;
using NzbDrone.Core.Parser.Model;
using NzbDrone.Core.Qualities;
using NzbDrone.Core.RootFolders;
using NzbDrone.Core.Test.Framework;

namespace NzbDrone.Core.Test.DecisionEngineTests
{
    [TestFixture]
    public class LibrarySectionSpecificationFixture : CoreTest<LibrarySectionSpecification>
    {
        // quality id, author id, has an audiobooks folder, accepted
        [TestCase(3, "58", true, true)]
        [TestCase(3, "audiobook-58", true, false)]
        [TestCase(12, "audiobook-58", true, true)]
        [TestCase(13, "audiobook-58", true, true)]
        [TestCase(12, "58", true, false)]
        [TestCase(12, "58", false, true)]
        public void should_keep_releases_in_their_section(int qualityId, string foreignAuthorId, bool hasAudiobooks, bool accepted)
        {
            Mocker.GetMock<IRootFolderService>()
                .Setup(s => s.HasSection(LibrarySection.Audiobooks))
                .Returns(hasAudiobooks);

            var remoteBook = new RemoteBook
            {
                Author = new Author { ForeignAuthorId = foreignAuthorId },
                ParsedBookInfo = new ParsedBookInfo { Quality = new QualityModel(Quality.FindById(qualityId)) }
            };

            Subject.IsSatisfiedBy(remoteBook, null).Accepted.Should().Be(accepted);
        }
    }
}
