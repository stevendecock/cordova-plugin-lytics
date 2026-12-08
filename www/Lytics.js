var exec = require('cordova/exec');

var SERVICE = 'LyticsPlugin';

function call(action, args) {
    return new Promise(function (resolve, reject) {
        exec(resolve, reject, SERVICE, action, args || []);
    });
}

module.exports = {
    initialize: function (options) {
        return call('initialize', [options || {}]);
    },
    identify: function (identity) {
        return call('identify', [identity || {}]);
    },
    trackEvent: function (eventName, properties) {
        return call('trackEvent', [eventName, properties || {}]);
    },
    trackScreen: function (screenName, properties) {
        return call('trackScreen', [screenName, properties || {}]);
    },
    setConsent: function (consent) {
        return call('setConsent', [consent || {}]);
    },
    optIn: function () {
        return call('optIn');
    },
    optOut: function () {
        return call('optOut');
    },
    flush: function () {
        return call('flush');
    },
    reset: function () {
        return call('reset');
    },
    getProfile: function () {
        return call('getProfile');
    },
    getCurrentIdentifier: function () {
        return call('getCurrentIdentifier');
    }
};
