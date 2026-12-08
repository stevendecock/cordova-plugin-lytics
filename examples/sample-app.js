'use strict';

async function runLyticsSample() {
    if (!window.LYTICS_API_KEY) {
        throw new Error('Provide the Lytics API token through the app configuration.');
    }

    await window.Lytics.initialize({
        apiKey: window.LYTICS_API_KEY,
        defaultStream: 'mobile_app',
        primaryIdentityKey: '_uid',
        anonymousIdentityKey: '_uid',
        defaultTable: 'user',
        requireConsent: true,
        logLevel: 'error'
    });

    await window.Lytics.setConsent({
        name: 'privacy-preference',
        consent: {
            documents: ['privacy-notice-v1'],
            consented: true
        }
    });

    await window.Lytics.identify({
        identifiers: { email: 'person@example.com' },
        attributes: { first_name: 'Person' },
        name: 'login'
    });

    await window.Lytics.trackScreen('home', { section: 'dashboard' });
    await window.Lytics.trackEvent('sample_event', { source: 'cordova' });

    return {
        identifier: await window.Lytics.getCurrentIdentifier(),
        profile: await window.Lytics.getProfile()
    };
}

window.runLyticsSample = runLyticsSample;
