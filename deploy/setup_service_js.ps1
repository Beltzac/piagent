$base = "$env:USERPROFILE\piagent\services\com.pi.agent.service"

$js = @'
var Service = require("webos-service");
var http = require("http");
var service = new Service("com.pi.agent.service");
var ACTIVE_HTTP = null;
var PORT = 9999;

function lunaCall(uri, params, callback) {
    if (typeof params === "function") { callback = params; params = {}; }
    service.call(uri, params, function(res) {
        callback(res.payload || res);
    });
}

service.register("start", function(message) {
    if (ACTIVE_HTTP) {
        message.respond({returnValue: true, status: "already_running", port: PORT});
        return;
    }
    var server = http.createServer(function(req, res) {
        res.setHeader("Access-Control-Allow-Origin", "*");
        res.setHeader("Content-Type", "application/json");
        if (req.method === "OPTIONS") { res.writeHead(200); res.end("{}"); return; }
        var url = req.url.split("?")[0];
        var body = "";
        req.on("data", function(c) { body += c; });
        req.on("end", function() {
            var params = {};
            try { if (body) params = JSON.parse(body); } catch(e) {}
            if (url === "/status") {
                res.writeHead(200); res.end(JSON.stringify({status:"ok", pid:process.pid})); return;
            }
            if (url.indexOf("/call/") === 0) {
                lunaCall("luna://" + url.substring(6), params, function(r) {
                    res.writeHead(200); res.end(JSON.stringify(r || {}));
                }); return;
            }
            var ep = {
                "/audio/volume": "luna://com.webos.audio/getVolume",
                "/audio/setVolume": "luna://com.webos.audio/setVolume",
                "/app/launch": "luna://com.webos.applicationManager/launch",
                "/app/list": "luna://com.webos.applicationManager/dev/listApps",
                "/app/close": "luna://com.webos.applicationManager/dev/closeByAppId",
                "/tv/inputs": "luna://com.webos.service.eim/getAllInputStatus",
                "/tv/switch": "luna://com.webos.service.eim/setChosenDevice",
                "/notification": "luna://com.webos.service.notification/createToast",
                "/media/play": "luna://com.webos.media/play",
                "/media/pause": "luna://com.webos.media/pause",
                "/media/stop": "luna://com.webos.media/stop"
            };
            if (ep[url]) {
                lunaCall(ep[url], params, function(r) {
                    res.writeHead(200); res.end(JSON.stringify(r || {}));
                }); return;
            }
            if (url === "/volume/up" || url === "/volume/down") {
                lunaCall("luna://com.webos.audio/getVolume", {}, function(vol) {
                    if (vol.returnValue) {
                        var v = url === "/volume/up" ? Math.min(100, vol.volume+5) : Math.max(0, vol.volume-5);
                        lunaCall("luna://com.webos.audio/setVolume", {volume:v}, function(r) {
                            r.newVolume = v; res.writeHead(200); res.end(JSON.stringify(r));
                        });
                    } else { res.writeHead(200); res.end(JSON.stringify(vol)); }
                }); return;
            }
            res.writeHead(404); res.end(JSON.stringify({error:"unknown",endpoints:Object.keys(ep)}));
        });
    });
    server.listen(PORT, "0.0.0.0", function() {
        ACTIVE_HTTP = server;
        console.log("[PiAgent] HTTP on port " + PORT);
    });
    message.respond({returnValue: true, port: PORT});
});

service.register("setup", function(message) {
    service.call("luna://com.webos.service.activitymanager/create", {
        activity: {
            name: "com.pi.agent.background",
            description: "Pi Agent keep-alive",
            type: { background: true, persist: true, explicit: true },
            callback: { method: "luna://com.pi.agent.service/start", params: {} },
            schedule: { interval: "5m" }
        },
        start: true,
        replace: true
    }, function(res) {
        message.respond({returnValue: true, activityResult: res.payload, note: "Activity scheduled"});
    });
});

service.register("luna", function(message) {
    var uri = message.payload.uri;
    if (!uri) { message.respond({returnValue:false,errorText:"Missing uri"}); return; }
    lunaCall(uri, message.payload.params || {}, function(res) {
        message.respond(res || {});
    });
});

console.log("[PiAgent] Service registered");
'@

[System.IO.File]::WriteAllText("$base\service.js", $js)
Write-Output "service.js created ($((Get-Item $base\service.js).Length) bytes)"
