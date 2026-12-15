import _ from 'lodash';
import { createSelector } from 'reselect';
import filterCollection from 'Utilities/Array/filterCollection';
import sortCollection from 'Utilities/Array/sortCollection';
import { filterByLibrarySection } from 'Utilities/Library/librarySections';
import createCustomFiltersSelector from './createCustomFiltersSelector';

function createClientSideCollectionSelector(section, uiSection) {
  return createSelector(
    (state) => _.get(state, section),
    (state) => _.get(state, uiSection),
    createCustomFiltersSelector(section, uiSection),
    (state, props) => (props ? props.librarySection : undefined),
    (sectionState, uiSectionState = {}, customFilters, librarySection) => {
      const state = Object.assign({}, sectionState, uiSectionState, { customFilters });
      state.items = filterByLibrarySection(state.items, librarySection);

      const filtered = filterCollection(state.items, state);
      const sorted = sortCollection(filtered, state);

      return {
        ...sectionState,
        ...uiSectionState,
        customFilters,
        items: sorted,
        totalItems: state.items.length
      };
    }
  );
}

export default createClientSideCollectionSelector;
