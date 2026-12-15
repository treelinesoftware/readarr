using FluentAssertions;
using NUnit.Framework;
using NzbDrone.Core.Books;

namespace NzbDrone.Core.Test.MusicTests
{
    [TestFixture]
    public class LibrarySectionsFixture
    {
        [TestCase("58", LibrarySection.Books, "58")]
        [TestCase("58", LibrarySection.Audiobooks, "audiobook-58")]
        [TestCase("audiobook-58", LibrarySection.Audiobooks, "audiobook-58")]
        [TestCase("audiobook-58", LibrarySection.Books, "58")]
        [TestCase(null, LibrarySection.Audiobooks, null)]
        public void should_move_id_to_section(string id, LibrarySection section, string expected)
        {
            LibrarySections.ToSectionId(id, section).Should().Be(expected);
        }

        [TestCase("58", LibrarySection.Books, "58")]
        [TestCase("audiobook-58", LibrarySection.Audiobooks, "58")]
        [TestCase(null, LibrarySection.Books, null)]
        public void should_read_section_and_provider_id(string id, LibrarySection section, string providerId)
        {
            LibrarySections.FromForeignId(id).Should().Be(section);
            LibrarySections.ToProviderId(id).Should().Be(providerId);
        }
    }
}
