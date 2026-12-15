import PropTypes from 'prop-types';
import React from 'react';
import AuthorPoster from 'Author/AuthorPoster';
import Label from 'Components/Label';
import { kinds } from 'Helpers/Props';
import { AUDIOBOOKS } from 'Utilities/Library/librarySections';
import styles from './AuthorSearchResult.css';

function AuthorSearchResult(props) {
  const {
    match,
    name,
    section,
    images,
    tags
  } = props;

  let tag = null;

  if (match.key === 'tags.label') {
    tag = tags[match.arrayIndex];
  }

  return (
    <div className={styles.result}>
      <AuthorPoster
        className={styles.poster}
        images={images}
        size={250}
        lazy={false}
        overflow={true}
      />

      <div className={styles.titles}>
        <div className={styles.title}>
          {name}
          {section === AUDIOBOOKS && ' (Audiobooks)'}
        </div>

        {
          tag ?
            <div className={styles.tagContainer}>
              <Label
                key={tag.id}
                kind={kinds.INFO}
              >
                {tag.label}
              </Label>
            </div> :
            null
        }
      </div>
    </div>
  );
}

AuthorSearchResult.propTypes = {
  name: PropTypes.string.isRequired,
  section: PropTypes.string,
  images: PropTypes.arrayOf(PropTypes.object).isRequired,
  tags: PropTypes.arrayOf(PropTypes.object).isRequired,
  match: PropTypes.object.isRequired
};

export default AuthorSearchResult;
