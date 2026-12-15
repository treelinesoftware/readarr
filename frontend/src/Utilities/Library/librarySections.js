export const BOOKS = 'books';
export const AUDIOBOOKS = 'audiobooks';

const AUDIOBOOK_ID_PREFIX = 'audiobook-';

export const librarySectionOptions = [
  { key: BOOKS, value: 'Books' },
  { key: AUDIOBOOKS, value: 'Audiobooks' }
];

export function filterByLibrarySection(items, librarySection) {
  if (!librarySection) {
    return items;
  }

  return items.filter((item) => (item.section || BOOKS) === librarySection);
}

// Entries in the Audiobooks section have tagged ids, which Goodreads doesn't know
export function getProviderId(foreignId) {
  return foreignId && foreignId.startsWith(AUDIOBOOK_ID_PREFIX) ?
    foreignId.substring(AUDIOBOOK_ID_PREFIX.length) :
    foreignId;
}

export function isAudiobookPath(pathname) {
  return pathname.startsWith('/audiobooks') ||
    pathname.startsWith(`/author/${AUDIOBOOK_ID_PREFIX}`) ||
    pathname.startsWith(`/book/${AUDIOBOOK_ID_PREFIX}`);
}

export function getAddNewPath(librarySection) {
  return librarySection === AUDIOBOOKS ? '/audiobooks/add' : '/add/search';
}
