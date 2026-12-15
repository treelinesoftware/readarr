import { AUDIOBOOKS, filterByLibrarySection } from './librarySections';

// The add dialogs remember their last used options separately for each section.
// Audiobooks start with the profiles of their root folder, because the first
// quality profile in the list is normally one for ebooks.
export function getAddDefaultsKey(type, librarySection) {
  if (librarySection === AUDIOBOOKS) {
    return type === 'author' ? 'audiobookAuthorDefaults' : 'audiobookBookDefaults';
  }

  return type === 'author' ? 'authorDefaults' : 'bookDefaults';
}

export function getFolderProfiles(rootFolders, librarySection, path) {
  if (librarySection !== AUDIOBOOKS) {
    return {};
  }

  const folder = rootFolders.find((f) => f.path === path);

  if (!folder) {
    return {};
  }

  return {
    qualityProfileId: folder.defaultQualityProfileId,
    metadataProfileId: folder.defaultMetadataProfileId
  };
}

function getAddDefaults(searchState, type, librarySection, rootFolders) {
  const defaults = searchState[getAddDefaultsKey(type, librarySection)];

  if (librarySection !== AUDIOBOOKS) {
    return defaults;
  }

  const folders = filterByLibrarySection(rootFolders, librarySection);
  const folder = folders.find((f) => f.path === defaults.rootFolderPath) || folders[0];

  if (!folder) {
    return defaults;
  }

  return {
    ...defaults,
    qualityProfileId: defaults.qualityProfileId || folder.defaultQualityProfileId,
    metadataProfileId: defaults.metadataProfileId || folder.defaultMetadataProfileId
  };
}

export default getAddDefaults;
