using FluentAssertions;
using NUnit.Framework;
using NzbDrone.Core.Books;
using NzbDrone.Core.MediaFiles.BookImport.Specifications;
using NzbDrone.Core.Parser.Model;
using NzbDrone.Core.RootFolders;
using NzbDrone.Core.Test.Framework;

namespace NzbDrone.Core.Test.MediaFiles.BookImport.Specifications
{
    [TestFixture]
    public class LibrarySectionSpecificationFixture : CoreTest<LibrarySectionSpecification>
    {
        // file, book id, has an audiobooks folder, already in the library, accepted
        [TestCase("book.epub", "1", true, false, true)]
        [TestCase("book.m4b", "audiobook-1", true, false, true)]
        [TestCase("book.epub", "audiobook-1", true, false, false)]
        [TestCase("book.m4b", "1", true, false, false)]
        [TestCase("book.m4b", "1", true, true, true)]
        [TestCase("book.m4b", "1", false, false, true)]
        public void should_keep_files_in_their_section(string file, string foreignBookId, bool hasAudiobooks, bool existing, bool accepted)
        {
            Mocker.GetMock<IRootFolderService>()
                .Setup(s => s.HasSection(LibrarySection.Audiobooks))
                .Returns(hasAudiobooks);

            var localBook = new LocalBook
            {
                Path = file,
                ExistingFile = existing,
                Book = new Book { ForeignBookId = foreignBookId }
            };

            Subject.IsSatisfiedBy(localBook, null).Accepted.Should().Be(accepted);
        }
    }
}
