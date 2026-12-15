import PropTypes from 'prop-types';
import React from 'react';
import scrollPositions from 'Store/scrollPositions';

function withScrollPosition(WrappedComponent, scrollPositionKey) {
  function ScrollPosition(props) {
    const {
      history
    } = props;

    const key = typeof scrollPositionKey === 'function' ? scrollPositionKey(props) : scrollPositionKey;

    const scrollTop = history.action === 'POP' || (history.location.state && history.location.state.restoreScrollPosition) ?
      scrollPositions[key] :
      0;

    return (
      <WrappedComponent
        {...props}
        scrollTop={scrollTop}
      />
    );
  }

  ScrollPosition.propTypes = {
    history: PropTypes.object.isRequired
  };

  return ScrollPosition;
}

export default withScrollPosition;
