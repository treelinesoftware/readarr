using System.Collections.Generic;
using System.Linq;
using FluentAssertions;
using Moq;
using NUnit.Framework;
using NzbDrone.Core.ImportLists;
using NzbDrone.Core.Parser.Model;
using NzbDrone.Core.Test.Framework;

namespace NzbDrone.Core.Test.ImportListTests
{
    public class FetchAndParseImportListServiceFixture : CoreTest<FetchAndParseImportListService>
    {
        private static IImportList GivenList(int id, params string[] books)
        {
            var list = new Mock<IImportList>();
            list.SetupGet(x => x.Definition).Returns(new ImportListDefinition { Id = id });
            list.SetupGet(x => x.Name).Returns("List " + id);
            list.Setup(x => x.Fetch())
                .Returns(books.Select(x => new ImportListItemInfo { ImportListId = id, Author = "Author", Book = x }).ToList());

            return list.Object;
        }

        private void GivenLists(params IImportList[] lists)
        {
            Mocker.GetMock<IImportListFactory>()
                .Setup(x => x.AutomaticAddEnabled(It.IsAny<bool>()))
                .Returns(lists.ToList());
        }

        [Test]
        public void should_keep_same_book_from_different_lists()
        {
            GivenLists(GivenList(1, "Book"), GivenList(2, "Book"));

            Subject.Fetch().Select(x => x.ImportListId).Should().BeEquivalentTo(new[] { 1, 2 });
        }

        [Test]
        public void should_drop_repeats_within_a_list()
        {
            GivenLists(GivenList(1, "Book", "Book"));

            Subject.Fetch().Should().HaveCount(1);
        }
    }
}
