using System.Collections.Generic;
using FluentAssertions;
using Moq;
using NUnit.Framework;
using NzbDrone.Core.Books;
using NzbDrone.Core.MediaFiles.BookImport.Identification;
using NzbDrone.Core.MetadataSource;
using NzbDrone.Core.MetadataSource.Goodreads;
using NzbDrone.Core.Parser.Model;
using NzbDrone.Core.RootFolders;
using NzbDrone.Core.Test.Framework;

namespace NzbDrone.Core.Test.MediaFiles.BookImport.Identification
{
    [TestFixture]
    public class CandidateServiceFixture : CoreTest<CandidateService>
    {
        [Test]
        public void should_not_throw_on_goodreads_exception()
        {
            Mocker.GetMock<ISearchForNewBook>()
                .Setup(s => s.SearchForNewBook(It.IsAny<string>(), It.IsAny<string>(), true, It.IsAny<LibrarySection>()))
                .Throws(new GoodreadsException("Bad search"));

            var edition = new LocalEdition
            {
                LocalBooks = new List<LocalBook>
                {
                    new LocalBook
                    {
                        FileTrackInfo = new ParsedTrackInfo
                        {
                            Authors = new List<string> { "Author" },
                            BookTitle = "Book"
                        }
                    }
                }
            };

            Subject.GetRemoteCandidates(edition, null).Should().BeEmpty();
        }

        [TestCase(LibrarySection.Books)]
        [TestCase(LibrarySection.Audiobooks)]
        public void should_only_match_authors_in_the_section_of_the_root_folder(LibrarySection section)
        {
            var authors = new List<Author>
            {
                new Author { AuthorMetadataId = 1, ForeignAuthorId = "123" },
                new Author { AuthorMetadataId = 2, ForeignAuthorId = "audiobook-123" }
            };

            Mocker.GetMock<IRootFolderService>()
                .Setup(s => s.GetBestRootFolder(It.IsAny<string>()))
                .Returns(new RootFolder { Section = section });

            Mocker.GetMock<IAuthorService>().Setup(s => s.GetCandidates("Author")).Returns(authors);
            Mocker.GetMock<IBookService>().Setup(s => s.GetCandidates(It.IsAny<int>(), It.IsAny<string>())).Returns(new List<Book>());
            Mocker.GetMock<IEditionService>().Setup(s => s.GetCandidates(It.IsAny<int>(), It.IsAny<string>())).Returns(new List<Edition>());

            var edition = new LocalEdition
            {
                LocalBooks = new List<LocalBook>
                {
                    new LocalBook
                    {
                        Path = "/library/Author/Book.m4b",
                        FileTrackInfo = new ParsedTrackInfo { Authors = new List<string> { "Author" }, BookTitle = "Book" }
                    }
                }
            };

            Subject.GetDbCandidatesFromTags(edition, null, false);

            Mocker.GetMock<IBookService>().Verify(s => s.GetCandidates(1, "Book"), section == LibrarySection.Books ? Times.AtLeastOnce() : Times.Never());
            Mocker.GetMock<IBookService>().Verify(s => s.GetCandidates(2, "Book"), section == LibrarySection.Audiobooks ? Times.AtLeastOnce() : Times.Never());
        }
    }
}
