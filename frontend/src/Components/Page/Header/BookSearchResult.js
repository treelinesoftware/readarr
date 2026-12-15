import PropTypes from 'prop-types';
import React from 'react';
import AuthorPoster from 'Author/AuthorPoster';
import { AUDIOBOOKS } from 'Utilities/Library/librarySections';
import styles from './BookSearchResult.css';

function BookSearchResult(props) {
  const {
    name,
    section,
    images
  } = props;

  return (
    <div className={styles.result}>
      <AuthorPoster
        className={styles.poster}
        images={images}
        coverType={'cover'}
        size={250}
        lazy={false}
        overflow={true}
      />

      <div className={styles.titles}>
        <div className={styles.title}>
          {name}
          {section === AUDIOBOOKS && ' (Audiobooks)'}
        </div>
      </div>
    </div>
  );
}

BookSearchResult.propTypes = {
  name: PropTypes.string.isRequired,
  section: PropTypes.string,
  images: PropTypes.arrayOf(PropTypes.object).isRequired,
  tags: PropTypes.arrayOf(PropTypes.object).isRequired,
  match: PropTypes.object.isRequired
};

export default BookSearchResult;
