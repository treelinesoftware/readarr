using System.Linq;
using FluentAssertions;
using Moq;
using NUnit.Framework;
using NzbDrone.Core.Indexers.Newznab;
using NzbDrone.Core.IndexerSearch.Definitions;
using NzbDrone.Core.Test.Framework;

namespace NzbDrone.Core.Test.IndexerTests.NewznabTests
{
    public class NewznabRequestGeneratorFixture : CoreTest<NewznabRequestGenerator>
    {
        private BookSearchCriteria _singleBookSearchCriteria;
        private NewznabCapabilities _capabilities;

        [SetUp]
        public void SetUp()
        {
            Subject.Settings = new NewznabSettings()
            {
                BaseUrl = "http://127.0.0.1:1234/",
                Categories = new[] { 1, 2 },
                ApiKey = "abcd",
            };

            _singleBookSearchCriteria = new BookSearchCriteria
            {
                Author = new Books.Author { Name = "Alien Ant Farm" },
                BookTitle = "TruANT"
            };

            _capabilities = new NewznabCapabilities();

            Mocker.GetMock<INewznabCapabilitiesProvider>()
                .Setup(v => v.GetCapabilities(It.IsAny<NewznabSettings>()))
                .Returns(_capabilities);
        }

        [Test]
        public void should_use_all_categories_for_feed()
        {
            var results = Subject.GetRecentRequests();

            results.GetAllTiers().Should().HaveCount(1);

            var page = results.GetAllTiers().First().First();

            page.Url.Query.Should().Contain("&cat=1,2,3030&");
        }

        [TestCase("58", "&cat=1,2&")]
        [TestCase("audiobook-58", "&cat=3030&")]
        public void should_search_the_categories_of_the_authors_section(string foreignAuthorId, string expected)
        {
            _singleBookSearchCriteria.Author.ForeignAuthorId = foreignAuthorId;

            var results = Subject.GetSearchRequests(_singleBookSearchCriteria);

            results.GetAllTiers().First().First().Url.Query.Should().Contain(expected);
        }

        [Test]
        public void should_not_search_for_audiobooks_without_audiobook_categories()
        {
            Subject.Settings.AudiobookCategories = System.Array.Empty<int>();
            _singleBookSearchCriteria.Author.ForeignAuthorId = "audiobook-58";

            Subject.GetSearchRequests(_singleBookSearchCriteria).GetAllTiers().SelectMany(x => x).Should().BeEmpty();
        }

        [Test]
        [Ignore("Disabled since no usenet indexers seem to support it")]
        public void should_search_by_author_and_book_if_supported()
        {
            _capabilities.SupportedBookSearchParameters = new[] { "q", "author", "title" };

            var results = Subject.GetSearchRequests(_singleBookSearchCriteria);
            results.GetTier(0).Should().HaveCount(1);

            var page = results.GetAllTiers().First().First();

            page.Url.Query.Should().Contain("author=Alien%20Ant%20Farm");
            page.Url.Query.Should().Contain("title=TruANT");
        }
    }
}
