// PiAgent v4 (final) - HTTP bridge to LG webOS Luna bus
// Uses luna-send-pub via child_process.spawn
var http = require('http');
var spawn = require('child_process').spawn;
var PORT = 9999;

// Execute luna-send-pub and return parsed response
function luna(uri, params, callback) {
    var json = JSON.stringify(params || {});
    var output = '';
    var child = spawn('/usr/bin/luna-send-pub', ['-i', '-n', '1', uri, json]);
    
    child.stdout.on('data', function(d) { output += d.toString(); });
    child.on('close', function() {
        try { callback(JSON.parse(output.trim())); }
        catch(e) { callback({returnValue: false, error: 'parse', raw: output.substring(0,100)}); }
    });
    child.on('error', function(e) { callback({returnValue: false, error: e.message}); });
    setTimeout(function() { try { child.kill(); } catch(e) {} }, 5000);
}

// Known working public bus endpoints
var endpoints = {
    // Audio (public API: "settings" group)
    '/audio/volume':     'luna://com.webos.audio/getVolume',
    '/audio/setVolume':  'luna://com.webos.audio/setVolume',
    
    // App management (public: launch only)
    '/app/launch':       'luna://com.webos.applicationManager/launch',
    
    // System settings (public: config.getConfigs / settingsservice.getSystemSettings)
    '/settings/get':     'luna://com.webos.settingsservice/getSystemSettings',
    '/config/get':       'luna://com.webos.service.config/getConfigs',
};

// Known app IDs
var apps = {
    'livetv':    'com.webos.app.livetv',
    'hdmi1':     'com.webos.app.hdmi1',
    'hdmi2':     'com.webos.app.hdmi2',
    'hdmi3':     'com.webos.app.hdmi3',
    'youtube':   'youtube.leanback.v4',
    'netflix':   'netflix',
    'browser':   'com.webos.app.browser',
    'settings':  'com.palm.app.settings',
    'store':     'com.webos.app.discovery',
    'photos':    'com.webos.app.photovideo',
    'music':     'com.webos.app.music',
    'smartshare':'com.webos.app.smartshare',
};

var server = http.createServer(function(req, res) {
    res.setHeader('Access-Control-Allow-Origin', '*');
    res.setHeader('Content-Type', 'application/json');
    if (req.method === 'OPTIONS') { res.writeHead(200); res.end('{}'); return; }
    
    var url = req.url.split('?')[0];
    var body = '';
    req.on('data', function(c) { body += c; });
    req.on('end', function() {
        var params = {};
        try { if (body) params = JSON.parse(body); } catch(e) {}
        
        // Parse query string for GET convenience
        var qi = req.url.indexOf('?');
        if (qi >= 0) {
            req.url.substring(qi+1).split('&').forEach(function(p) {
                var kv = p.split('=');
                if (kv.length === 2) params[decodeURIComponent(kv[0])] = decodeURIComponent(kv[1]);
            });
        }
        
        // Status
        if (url === '/status') {
            res.writeHead(200);
            res.end(JSON.stringify({status:'ok',pid:process.pid,endpoints:Object.keys(endpoints)}));
            return;
        }
        
        // App launch shortcut: /launch/youtube, /launch/netflix, etc.
        if (url.indexOf('/launch/') === 0) {
            var appName = url.substring(8);
            var appId = apps[appName] || appName;
            luna('luna://com.webos.applicationManager/launch', {id: appId}, function(r) {
                res.writeHead(200); res.end(JSON.stringify(r));
            });
            return;
        }
        
        // Volume shortcut: /volume/up, /volume/down
        if (url === '/volume/up' || url === '/volume/down') {
            // First get current volume, then adjust
            luna('luna://com.webos.audio/getVolume', {}, function(vol) {
                if (vol.returnValue) {
                    var newVol = url === '/volume/up' ? Math.min(100, vol.volume + 5) : Math.max(0, vol.volume - 5);
                    luna('luna://com.webos.audio/setVolume', {volume: newVol}, function(r) {
                        r.newVolume = newVol;
                        res.writeHead(200); res.end(JSON.stringify(r));
                    });
                } else {
                    res.writeHead(200); res.end(JSON.stringify(vol));
                }
            });
            return;
        }
        
        // Dynamic call: /call/SERVICE/METHOD
        if (url.indexOf('/call/') === 0) {
            luna('luna://' + url.substring(6), params, function(r) {
                res.writeHead(200); res.end(JSON.stringify(r));
            });
            return;
        }
        
        // Known endpoints
        if (endpoints[url]) {
            luna(endpoints[url], params, function(r) {
                res.writeHead(200); res.end(JSON.stringify(r));
            });
            return;
        }
        
        // App list
        if (url === '/apps') {
            res.writeHead(200);
            res.end(JSON.stringify({apps: Object.keys(apps).map(function(k) {
                return {name: k, id: apps[k]};
            })}));
            return;
        }
        
        res.writeHead(404);
        res.end(JSON.stringify({
            error: 'Unknown endpoint',
            available: Object.keys(endpoints),
            shortcuts: ['/launch/{app}', '/volume/up', '/volume/down', '/apps'],
            dynamic: '/call/SERVICE/METHOD'
        }));
    });
});

server.listen(PORT, '0.0.0.0', function() {
    console.log('[PiAgent] HTTP bridge on port ' + PORT);
});

// Keep-alive ping every 60s
setInterval(function() {
    luna('luna://com.webos.audio/getVolume', {}, function() {});
}, 60000);

process.on('SIGTERM', function() { server.close(); process.exit(0); });
