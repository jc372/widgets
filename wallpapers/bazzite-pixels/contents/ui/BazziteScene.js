.pragma library
.import "StarshipShape.js" as Starship

var cycleLength = 96
var restPhase = 86
var tau = Math.PI * 2
var carveCell = 7
var ignition = 9.24
var salvoSpacing = .94
var shotTravel = .32
var salvoCount = 3

var glyphs = [
    ["11110","10001","10001","11110","10001","10001","11110"],
    ["00000","00000","01110","00001","01111","10001","01111"],
    ["00000","00000","11111","00010","00100","01000","11111"],
    ["00000","00000","11111","00010","00100","01000","11111"],
    ["00100","00000","01100","00100","00100","00100","01110"],
    ["01000","01000","11110","01000","01000","01001","00110"],
    ["00000","00000","01110","10001","11111","10000","01111"]
]
var palettes = [
    ["#82f7ff", "#a1bcff", "#ddadff"],
    ["#a6ecff", "#e8acff", "#ffadd2"],
    ["#95ffdc", "#86dfff", "#b5bfff"]
]
var carvings = []
var pixels = []
var links = []
var stars = []
var dust = []

function random(seed, salt) {
    var n = Math.sin(seed * 12.9898 + salt * 78.233) * 43758.5453
    return n - Math.floor(n)
}

function clamp(x) {
    return Math.max(0, Math.min(1, x))
}

function smooth(start, end, value) {
    var x = clamp((value - start) / (end - start))
    return x * x * (3 - 2 * x)
}

function mix(a, b, fraction) {
    return a + (b - a) * fraction
}

for (var letter = 0; letter < glyphs.length; letter++) {
    var path = []
    for (var row = 0; row < 7; row++) {
        // Traverse each line in the opposite direction to the last.
        for (var j = 0; j < 5; j++) {
            var col = row % 2 ? 4 - j : j
            if (glyphs[letter][row][col] !== "1")
                continue
            var seed = (letter * 6 + col) * 7 + row
            var point = {
                x: letter * 6 + col - 20, y: row - 3, letter: letter,
                scatter: random(seed, 5), drift: random(seed, 9),
                turn: random(seed, 13), flare: random(seed, 17)
            }
            path.push(point)
            pixels.push(point)
        }
    }
    path[Math.floor(path.length / 2)].leader = true
    for (var a = 0; a < path.length; a++) {
        for (var b = a + 1; b < path.length; b++) {
            var dx = Math.abs(path[a].x - path[b].x)
            var dy = Math.abs(path[a].y - path[b].y)
            if (dx <= 1 && dy <= 1)
                links.push([path[a], path[b]])
        }
    }
    carvings.push(path)
}

for (var i = 0; i < 175; i++) {
    stars.push([random(i, 21), random(i, 22), random(i, 23), random(i, 24)])
}
for (var n = 0; n < 48; n++) {
    dust.push([random(n, 31), random(n, 32), random(n, 33), random(n, 34)])
}

function oval(ctx, x, y, radius, squash, rotation, start, end) {
    ctx.save()
    ctx.translate(x, y)
    ctx.rotate(rotation)
    ctx.scale(1, squash)
    ctx.beginPath()
    ctx.arc(0, 0, radius, start, end)
    ctx.restore()
}

function glow(ctx, x, y, radius, inner, outer) {
    var g = ctx.createRadialGradient(x, y, 0, x, y, radius)
    g.addColorStop(0, inner)
    g.addColorStop(1, outer)
    ctx.fillStyle = g
    ctx.fillRect(x - radius, y - radius, radius * 2, radius * 2)
}

function line(ctx, x, y, endX, endY, color, width) {
    ctx.beginPath()
    ctx.moveTo(x, y)
    ctx.lineTo(endX, endY)
    ctx.strokeStyle = color
    ctx.lineWidth = width
    ctx.stroke()
}

function diamond(ctx, x, y, size, color) {
    ctx.beginPath()
    ctx.moveTo(x, y - size)
    ctx.lineTo(x + size * .32, y - size * .26)
    ctx.lineTo(x + size, y)
    ctx.lineTo(x + size * .32, y + size * .26)
    ctx.lineTo(x, y + size)
    ctx.lineTo(x - size * .32, y + size * .26)
    ctx.lineTo(x - size, y)
    ctx.lineTo(x - size * .32, y - size * .26)
    ctx.closePath()
    ctx.fillStyle = color
    ctx.fill()
}

function background(ctx, width, height, t, lensX, lensY, horizon) {
    var shorter = Math.min(width, height)
    ctx.fillStyle = "#010205"
    ctx.fillRect(0, 0, width, height)
    glow(ctx, width * .37, height * .46, shorter * .86, "#0b1120", "rgba(6,9,16,0)")
    for (var i = 0; i < stars.length; i++) {
        var s = stars[i]
        var x = ((s[0] + .009 * Math.sin(t / cycleLength * tau) * s[3] + 1) % 1) * width
        var y = s[1] * height
        if (horizon > 1) {
            var dx = x - lensX
            var dy = y - lensY
            var distance = Math.sqrt(dx * dx + dy * dy)
            if (distance < horizon * .50)
                continue
            var bend = .48 * horizon * horizon / (distance * distance)
            x += dx * bend
            y += dy * bend
        }
        var size = Math.max(.7, shorter / 800) * (.45 + .9 * s[2])
        ctx.globalAlpha = .12 + s[3] * .56 + .08 * Math.sin(t + i)
        if (i % 27 === 0)
            diamond(ctx, x, y, size * 1.8, "#c9e8ff")
        else {
            ctx.fillStyle = i % 3 ? "#c7d6fd" : "#ffc6e7"
            ctx.fillRect(x, y, size, size)
        }
    }
    ctx.globalAlpha = 1
}

function comet(ctx, t, start, length, leftToRight, color, height) {
    var p = (t - start) / length
    if (p <= 0 || p >= 1)
        return
    var direction = leftToRight ? 1 : -1
    var x = direction * mix(-490, 500, p)
    var y = height + p * 155
    var trail = ctx.createLinearGradient(x - direction * 145, y - 24, x, y)
    trail.addColorStop(0, "rgba(160,210,255,0)")
    trail.addColorStop(1, color)
    ctx.globalAlpha = Math.sin(p * Math.PI)
    line(ctx, x - direction * 145, y - 24, x, y, trail, 2.5)
    diamond(ctx, x, y, 7, "#eefaff")
    ctx.globalAlpha = 1
}

function meteorShower(ctx, time, start, span, direction, edgeX) {
    for (var i = 0; i < 13; i++) {
        var seed = dust[i + 8]
        var p = (time - start - seed[0] * 1.35) / span
        if (p <= 0 || p >= 1)
            continue
        var x = direction * mix(-edgeX * 1.1, edgeX * 1.1, p)
        var y = -315 + 138 * seed[1] + p * (70 + seed[3] * 50)
        var dx = direction * (26 + 120 * seed[2])
        var dy = 4 + 16 * seed[2]
        var trail = ctx.createLinearGradient(x - dx, y - dy, x, y)
        trail.addColorStop(0, "rgba(114,167,248,0)")
        trail.addColorStop(.75, "rgba(130,183,255,.42)")
        trail.addColorStop(1, "#eef4ff")
        ctx.globalAlpha = Math.sin(p * Math.PI) * (.24 + seed[3] * .48)
        line(ctx, x - dx, y - dy, x, y, trail, .7 + seed[2] * 1.2)
    }
    ctx.globalAlpha = 1
}

function moonTransit(ctx, time, edgeX) {
    var p = smooth(4.85, 13.85, time)
    var alpha = smooth(4.75, 5.75, time) * (1 - smooth(12.55, 13.85, time))
    if (alpha <= 0)
        return
    var x = mix(edgeX, -edgeX * .88, p)
    var y = -71 - Math.sin(p * Math.PI) * 54
    var r = 35 + 8 * p
    ctx.save()
    ctx.translate(x, y)
    ctx.globalAlpha = alpha
    oval(ctx, 0, 0, r, 1, 0, 0, tau)
    ctx.clip()
    var light = ctx.createRadialGradient(-r * .57, -r * .55, r * .07, r * .08, r * .15, r * 1.02)
    light.addColorStop(0, "#b9bac2")
    light.addColorStop(.53, "#656977")
    light.addColorStop(.78, "#242a38")
    light.addColorStop(1, "#070911")
    ctx.fillStyle = light
    ctx.fillRect(-r, -r, r * 2, r * 2)
    for (var i = 0; i < 24; i++) {
        var s = dust[i]
        var cx = (s[0] - .56) * r * 1.9
        var cy = (s[1] - .5) * r * 1.9
        var size = r * (.03 + .15 * s[2])
        ctx.globalAlpha = alpha * (.34 - .24 * s[0])
        oval(ctx, cx, cy, size, .74, -.4, 0, tau)
        ctx.fillStyle = "#171a23"
        ctx.fill()
        oval(ctx, cx, cy, size, .74, -.4, .15, Math.PI * .93)
        ctx.lineWidth = .55
        ctx.strokeStyle = "#d2cdd0"
        ctx.stroke()
    }
    ctx.restore()
}

function orbit(ctx, radius, t, color, opacity, front) {
    ctx.globalAlpha = opacity
    oval(ctx, 0, 0, radius, .34, -.23, front ? 0 : Math.PI, front ? Math.PI : tau)
    ctx.strokeStyle = color
    ctx.lineWidth = front ? 1.9 : 1.1
    ctx.stroke()
    var angle = t * .62
    var x = radius * Math.cos(angle)
    var y = radius * .34 * Math.sin(angle)
    if ((y >= 0) === front)
        diamond(ctx, x * .974 + y * .228, y * .974 - x * .228, 5.5, color)
    ctx.globalAlpha = 1
}

function pulse(ctx, t, start, length, radius, color) {
    var p = (t - start) / length
    if (p <= 0 || p >= 1)
        return
    ctx.globalAlpha = Math.sin(Math.PI * p) * .7
    oval(ctx, 0, 2, radius * (.14 + .86 * (1 - Math.pow(1 - p, 2))), .48, -.10, 0, tau)
    ctx.strokeStyle = color
    ctx.lineWidth = 2.2 - p
    ctx.stroke()
    ctx.globalAlpha = 1
}

function globe(ctx, r, image) {
    if (image) {
        ctx.drawImage(image, -r, -r, r * 2, r * 2)
        return
    }
    ctx.fillStyle = "#0d1e38"
    ctx.fillRect(-r, -r, 2 * r, 2 * r)
}

function crackY(x) {
    // Open a wider fault outside the lettering, where there are no pixel rows to cut through.
    var outside = smooth(146, 196, Math.abs(x))
    return carveCell * .5 + (.55 + 5 * outside) * Math.sin(x * .069)
             + (.3 + 2.5 * outside) * Math.sin(x * .19)
}

function crackPath(ctx, r, fraction) {
    var left = -r - 12
    var end = mix(left, r + 12, fraction)
    ctx.moveTo(left, crackY(left))
    for (var x = left + 7; x < end; x += 7)
        ctx.lineTo(x, crackY(x))
    ctx.lineTo(end, crackY(end))
}

function etchedPixel(ctx, p, strength) {
    var x = p.x * carveCell
    var y = p.y * carveCell
    ctx.globalAlpha = strength
    ctx.fillStyle = "rgba(84,21,8,.87)"
    ctx.fillRect(x - 3.45, y - 3.45, 6.9, 6.9)
    ctx.fillStyle = "rgba(255,108,31,.73)"
    ctx.fillRect(x - 2.95, y - 2.95, 5.9, 5.9)
    ctx.fillStyle = "#fff2b8"
    ctx.fillRect(x - 2.1, y - 2.1, 4.2, 4.2)
    ctx.globalAlpha = 1
}

function halfPose(split, side) {
    var offset = split * side
    return { x: offset * 59, y: offset * 104, angle: offset * .24 }
}

function fractureFace(ctx, radius, half, depth, fade) {
    var width = radius * .99
    ctx.save()
    ctx.beginPath()
    ctx.moveTo(-width, crackY(-width))
    for (var i = 1; i <= 32; i++) {
        var x = mix(-width, width, i / 32)
        ctx.lineTo(x, crackY(x))
    }
    for (var j = 32; j >= 0; j--) {
        var ratio = j / 32
        var edgeX = mix(-width, width, ratio)
        var thickness = depth * Math.pow(Math.sin(ratio * Math.PI), .68)
                      * (.83 + .17 * Math.sin(ratio * 33))
        ctx.lineTo(edgeX, crackY(edgeX) - half * thickness)
    }
    ctx.closePath()
    ctx.clip()
    ctx.globalAlpha = fade
    var rock = ctx.createLinearGradient(0, 3, 0, 3 - half * depth)
    rock.addColorStop(0, "#ffb16a")
    rock.addColorStop(.17, "#b34821")
    rock.addColorStop(.42, "#551e22")
    rock.addColorStop(.69, "#2c131e")
    rock.addColorStop(1, "#0b0912")
    ctx.fillStyle = rock
    ctx.fillRect(-width, -depth - 18, 2 * width, 2 * depth + 36)
    for (var k = 0; k < 42; k++) {
        var s = dust[k]
        var grainX = mix(-width, width, s[0])
        var grainY = crackY(grainX) - half * depth * (.07 + .85 * s[1])
        var trail = (s[2] + .1) * 41
        ctx.globalAlpha = fade * (.14 + .35 * (1 - s[1]))
        ctx.beginPath()
        ctx.moveTo(grainX, grainY)
        ctx.lineTo(grainX + trail * .36, grainY - half * 2.4)
        ctx.lineTo(grainX + trail, grainY - half * (1 + s[3] * 4))
        ctx.strokeStyle = k % 4 ? "#1c1018" : "#ff713b"
        ctx.lineWidth = .75 + s[3] * 1.5
        ctx.stroke()
    }
    ctx.restore()
}

function fractureBranches(ctx, radius, crack, fade) {
    for (var i = 0; i < 9; i++) {
        var s = dust[i + 7]
        var side = i % 2 ? 1 : -1
        var x = mix(-radius, radius, .12 + s[0] * .76)
        var start = (x + radius) / (2 * radius)
        var spread = smooth(start, start + .24, crack)
        if (spread <= 0)
            continue
        var reach = spread * (17 + s[2] * 51)
        var y = crackY(x)
        ctx.globalAlpha = fade * spread * (.42 + .42 * s[3])
        ctx.beginPath()
        ctx.moveTo(x, y)
        ctx.lineTo(x + 7 * side * spread, y + side * reach * .27)
        ctx.lineTo(x - 13 * side * spread, y + side * reach * .58)
        ctx.lineTo(x + 9 * side * spread, y + side * reach)
        ctx.strokeStyle = "rgba(239,89,40,.64)"
        ctx.lineWidth = 3.2
        ctx.stroke()
        ctx.strokeStyle = "#ffc17e"
        ctx.lineWidth = .9
        ctx.stroke()
    }
    ctx.globalAlpha = 1
}

function earth(ctx, y, radius, t, progress, split, fade, lifted, image) {
    ctx.save()
    ctx.translate(0, y)
    ctx.globalAlpha = fade
    glow(ctx, -radius * .34, -radius * .17, radius * 1.47,
         "rgba(49,107,185,.15)", "rgba(29,68,150,0)")
    var crack = smooth(13.9, 15.37, t)
    var heat = smooth(15.06, 15.52, t) * (1 - smooth(16.25, 18.75, t))
    if (heat > 0) {
        ctx.globalAlpha = heat * fade * .77
        glow(ctx, -radius * .37, 9, radius * .93, "rgba(255,100,34,.76)", "rgba(202,30,15,0)")
        glow(ctx, radius * .35, -6, radius * .87, "rgba(255,141,60,.67)", "rgba(218,44,22,0)")
    }
    var halves = split > 0 ? [-1, 1] : [0]
    for (var i = 0; i < halves.length; i++) {
        var half = halves[i]
        ctx.save()
        var pose = halfPose(split, half)
        ctx.translate(pose.x, pose.y)
        ctx.rotate(pose.angle)
        ctx.globalAlpha = fade
        if (half) {
            var depth = (half < 0 ? 59 : 32) * smooth(0, .8, split)
            if (depth > .5)
                fractureFace(ctx, radius, half, depth, fade)
            ctx.beginPath()
            crackPath(ctx, radius, 1)
            ctx.lineTo(radius + 12, half * (radius + 12))
            ctx.lineTo(-radius - 12, half * (radius + 12))
            ctx.closePath()
            ctx.clip()
        }
        oval(ctx, 0, 0, radius, 1, 0, 0, tau)
        ctx.strokeStyle = "rgba(80,138,191,.40)"
        ctx.lineWidth = 1.4
        ctx.stroke()
        ctx.clip()
        globe(ctx, radius, image)
        for (var j = 0; j < carvings.length; j++) {
            var path = carvings[j]
            var carved = progress[j] * path.length
            for (var k = 0; k < carved; k++)
                etchedPixel(ctx, path[k], fade * (1 - lifted) * Math.min(1, carved - k))
        }
        if (crack > 0) {
            fractureBranches(ctx, radius, crack, fade * (1 - split * .57))
            ctx.globalAlpha = fade * (.65 + .35 * Math.sin(crack * Math.PI))
            ctx.beginPath()
            crackPath(ctx, radius, crack)
            ctx.strokeStyle = "rgba(126,38,9,.72)"
            ctx.lineWidth = 9 + 11 * heat
            ctx.stroke()
            ctx.strokeStyle = "#e76b2c"
            ctx.lineWidth = 2.8 + 4.7 * heat
            ctx.stroke()
            ctx.strokeStyle = "#fff0a1"
            ctx.lineWidth = 1.2 + 1.45 * heat
            ctx.stroke()
        }
        ctx.restore()
    }
    ctx.restore()
}

function fractureDebris(ctx, time, earthY, radius) {
    if (time < 14.95 || time > 19.9)
        return
    for (var i = 0; i < dust.length; i++) {
        var s = dust[i]
        var elapsed = time - 14.95 - s[3] * .74
        if (elapsed <= 0)
            continue
        var travel = Math.pow(elapsed, .90)
        var startX = (s[0] - .5) * radius * 1.89
        var dx = (s[0] - .5) * (34 + 87 * s[2])
        var dy = (s[1] - .5) * (40 + 133 * s[2])
        var x = startX + dx * travel
        var y = earthY + crackY(startX) + dy * travel
        var fade = smooth(0, .12, elapsed) * (1 - smooth(1.35 + s[2], 4.1 + s[3] * .48, elapsed))
        if (fade <= 0)
            continue
        if (i % 4 === 0) {
            var size = 2.1 + s[2] * 5.9
            ctx.save()
            ctx.translate(x, y)
            ctx.rotate((s[1] - .5) * elapsed * 5.5 + s[0] * tau)
            ctx.globalAlpha = fade
            ctx.beginPath()
            ctx.moveTo(-size, -size * .15)
            ctx.lineTo(-size * .39, -size)
            ctx.lineTo(size * .72, -size * .43)
            ctx.lineTo(size, size * .55)
            ctx.lineTo(-size * .32, size * .78)
            ctx.closePath()
            ctx.fillStyle = "#3b2731"
            ctx.fill()
            line(ctx, -size * .39, -size, size * .72, -size * .43, "#ffab6c", 1.1)
            ctx.restore()
        } else {
            ctx.globalAlpha = fade * .82
            var tail = .07 + .16 * s[2]
            line(ctx, x - dx * tail, y - dy * tail, x, y,
                 i % 3 ? "#ff985a" : "#ffde9c", .75 + s[1] * 1.45)
        }
    }
    ctx.globalAlpha = 1
}

function titlePixel(ctx, x, y, size, color, alpha, shine) {
    ctx.globalAlpha = .2 * alpha
    ctx.fillStyle = color
    ctx.fillRect(x - size * .66, y - size * .66, size * 1.32, size * 1.32)
    ctx.globalAlpha = alpha
    ctx.fillStyle = shine ? "#f4fcff" : color
    ctx.fillRect(x - size * .5, y - size * .5, size, size)
    ctx.globalAlpha = alpha * .34
    ctx.fillStyle = "#f0fcff"
    ctx.fillRect(x - size * .5, y - size * .5, size, Math.max(.5, size * .10))
    ctx.globalAlpha = 1
}

function constellation(p, t) {
    var bob = Math.sin(t * 1.5 + p.letter * .55) * 2
    return [p.x * 12.7, -244 + p.y * 12.1 + bob]
}

function constellationLines(ctx, time) {
    var visible = smooth(7.45, 8.1, time) * (1 - smooth(ignition - .12, ignition + .58, time))
    if (visible <= 0)
        return
    ctx.globalAlpha = visible * .57
    for (var i = 0; i < links.length; i++) {
        var a = constellation(links[i][0], time)
        var b = constellation(links[i][1], time)
        line(ctx, a[0], a[1], b[0], b[1], "#76c6ff", .9)
    }
    ctx.globalAlpha = 1
}

function synchronizedVolley(ctx, time, earthY) {
    var age = time - ignition
    if (age <= 0 || age >= .55)
        return
    var head = Math.pow(clamp(age / shotTravel), 1.25)
    var tail = smooth(.07, .55, age)
    var energy = smooth(0, .075, age) * (1 - smooth(.32, .55, age))
    for (var i = 0; i < pixels.length; i++) {
        var p = pixels[i]
        var star = constellation(p, time)
        var x = p.x * carveCell
        var y = earthY + p.y * carveCell
        ctx.globalAlpha = energy * (.22 + p.flare * .48)
        line(ctx, mix(star[0], x, tail), mix(star[1], y, tail),
             mix(star[0], x, head), mix(star[1], y, head),
             p.flare > .58 ? "#e5f9ff" : "#97cfff", .55 + p.flare)
        if (head === 1) {
            ctx.globalAlpha = energy * (.35 + p.flare * .56)
            ctx.fillStyle = "#ffd29a"
            ctx.fillRect(x - 2, y - 2, 4, 4)
        }
    }
    ctx.globalAlpha = 1
}

function carveProgress(age) {
    var burns = Math.max(0, age - shotTravel) / salvoSpacing
    return clamp((Math.floor(burns) + smooth(0, .73, burns % 1)) / salvoCount)
}

function aim(path, progress, earthY) {
    var step = progress * Math.max(1, path.length - 1)
    var index = Math.floor(step)
    var from = path[index]
    var to = path[Math.min(index + 1, path.length - 1)]
    var shift = smooth(0, .68, step % 1)
    return [mix(from.x, to.x, shift) * carveCell,
            earthY + mix(from.y, to.y, shift) * carveCell]
}

function starCharge(ctx, star, target, time, letter) {
    var charge = smooth(-1.1, 0, time)
    if (charge <= 0)
        return
    var scale = .35 + .65 * charge
    var collapse = 1 - charge
    var dx = target[0] - star[0]
    var dy = target[1] - star[1]
    var bearing = Math.atan2(dy, dx)
    ctx.globalAlpha = charge * .82
    glow(ctx, star[0], star[1], 34 * scale, "rgba(147,210,255,.80)", "rgba(88,165,255,0)")
    line(ctx, star[0], star[1], star[0] + Math.cos(bearing) * 45 * charge,
         star[1] + Math.sin(bearing) * 45 * charge, "#e0f4ff", 1.4)
    for (var i = 0; i < 8; i++) {
        var a = i * tau / 8 + charge * 2.6 + letter * .8
        var r = 8 + collapse * (23 + i % 3 * 7)
        ctx.globalAlpha = charge * (.30 + .55 * (1 - collapse))
        line(ctx, star[0] + Math.cos(a + .24) * (r + 7), star[1] + Math.sin(a + .24) * (r + 7),
             star[0] + Math.cos(a) * r, star[1] + Math.sin(a) * r, "#abd9ff", 1.1)
    }
    diamond(ctx, star[0], star[1], 4 + 6 * charge, "#f1fbff")
    ctx.globalAlpha = 1
}

function starShot(ctx, star, target, age, letter) {
    var flight = clamp(age / shotTravel)
    var head = Math.pow(flight, 1.25)
    var tail = smooth(.035, .83, age)
    var x = mix(star[0], target[0], head)
    var y = mix(star[1], target[1], head)
    var fromX = mix(star[0], target[0], tail)
    var fromY = mix(star[1], target[1], tail)
    var energy = smooth(0, .05, age) * (1 - smooth(.60, .91, age))
    var color = letter % 2 ? "#9dbcff" : "#84efff"
    ctx.globalAlpha = energy * .17
    line(ctx, fromX, fromY, x, y, color, 19)
    ctx.globalAlpha = energy * .46
    line(ctx, fromX, fromY, x, y, color, 7)
    ctx.globalAlpha = energy * .92
    line(ctx, fromX, fromY, x, y, "#f1fbff", 2.1)
    if (flight < 1)
        glow(ctx, x, y, 15, "rgba(229,249,255,.9)", "rgba(96,180,255,0)")
    var departure = 1 - smooth(.06, .29, age)
    if (departure > 0) {
        ctx.globalAlpha = departure * energy
        glow(ctx, star[0], star[1], 43, "rgba(216,238,255,.78)", "rgba(105,142,255,0)")
        line(ctx, star[0] - 31 * departure, star[1], star[0] + 31 * departure, star[1],
             "rgba(193,224,255,.83)", 1.4)
    }
    ctx.globalAlpha = 1
}

function surfaceImpact(ctx, origin, age, seed, close) {
    var time = age - shotTravel
    if (time < 0 || time >= .61)
        return
    var expansion = time / .61
    var light = 1 - smooth(0, .51, time)
    var x = origin[0]
    var y = origin[1]
    ctx.globalAlpha = light * (close ? .82 : .49)
    glow(ctx, x, y, (close ? 52 : 31) + 16 * expansion,
         "rgba(255,223,153,.92)", "rgba(240,106,40,0)")
    ctx.globalAlpha = light * (.38 + .26 * Math.sin(expansion * Math.PI))
    oval(ctx, x, y, 7 + expansion * (close ? 78 : 44), .30, x * -.0018, 0, tau)
    ctx.strokeStyle = "#fac77c"
    ctx.lineWidth = 1.6 - expansion
    ctx.stroke()
    for (var i = 0; i < (close ? 16 : 7); i++) {
        var d = dust[(seed * 5 + i) % dust.length]
        var angle = d[0] * tau
        var distance = expansion * (13 + d[1] * (close ? 98 : 54))
        var px = x + Math.cos(angle) * distance
        var py = y + Math.sin(angle) * distance * .58 - 20 * Math.sin(expansion * Math.PI) * d[2]
        ctx.globalAlpha = light * (.34 + d[2] * .66)
        line(ctx, px - Math.cos(angle) * (4 + 6 * d[3]), py - Math.sin(angle) * 5,
             px, py, i % 4 ? "#ffbb65" : "#fff7d1", 1 + .55 * d[3])
    }
    ctx.globalAlpha = 1
}

function beamRibbon(ctx, fromX, fromY, toX, toY, nearWidth, farWidth, paint) {
    var dx = toX - fromX
    var dy = toY - fromY
    var length = Math.sqrt(dx * dx + dy * dy)
    if (length < 1)
        return
    var nx = -dy / length
    var ny = dx / length
    ctx.beginPath()
    ctx.moveTo(fromX + nx * nearWidth, fromY + ny * nearWidth)
    ctx.lineTo(toX + nx * farWidth, toY + ny * farWidth)
    ctx.lineTo(toX - nx * farWidth, toY - ny * farWidth)
    ctx.lineTo(fromX - nx * nearWidth, fromY - ny * nearWidth)
    ctx.closePath()
    ctx.fillStyle = paint
    ctx.fill()
}

function nearBeam(ctx, letter, arrival, impactX, impactY, edgeX, edgeY) {
    var cameraX = (letter === 0 ? -1 : letter === 3 ? .58 : 1) * edgeX
    var cameraY = (letter === 0 ? -.48 : letter === 3 ? -1.15 : -.32) * edgeY
    var head = Math.pow(clamp(arrival / shotTravel), 1.25)
    var tail = smooth(.47, .96, arrival)
    var fromX = mix(cameraX, impactX, tail)
    var fromY = mix(cameraY, impactY, tail)
    var toX = mix(cameraX, impactX, head)
    var toY = mix(cameraY, impactY, head)
    var opacity = smooth(0, .065, arrival) * (1 - smooth(.62, .96, arrival))
    var width = letter === 3 ? 109 : 86
    var nearWidth = mix(width, 2, tail)
    var farWidth = mix(width, 2, head)
    var gradient = ctx.createLinearGradient(cameraX, cameraY, impactX, impactY)
    gradient.addColorStop(0, "rgba(176,209,255,.30)")
    gradient.addColorStop(.51, "rgba(100,181,255,.58)")
    gradient.addColorStop(1, "rgba(255,214,151,.89)")

    // Build up the light across the beam so its edges fall off like a photographed flare.
    for (var layer = 9; layer >= 1; layer--) {
        var spread = layer / 9
        ctx.globalAlpha = opacity * (.025 + .22 * Math.pow(1 - spread, 1.7))
        beamRibbon(ctx, fromX, fromY, toX, toY, nearWidth * spread * 1.65,
                   farWidth * spread * (head === 1 ? 4.5 : .47), gradient)
    }
    ctx.globalAlpha = opacity * .92
    beamRibbon(ctx, fromX, fromY, toX, toY, nearWidth * .17, Math.max(.7, farWidth * .12), "#edf8ff")

    if (head < 1)
        glow(ctx, toX, toY, 9 + farWidth * .55, "rgba(227,247,255,.64)", "rgba(103,179,255,0)")
    ctx.globalAlpha = 1
}

function barrage(ctx, time, earthY, edgeX, edgeY) {
    var elapsed = time - ignition
    if (elapsed < -1.1 || elapsed >= salvoCount * salvoSpacing)
        return
    synchronizedVolley(ctx, time, earthY)
    for (var letter = 0; letter < carvings.length; letter++) {
        var path = carvings[letter]
        var star = constellation(path[Math.floor(path.length / 2)], time)
        if (elapsed < 0) {
            starCharge(ctx, star, aim(path, 0, earthY), elapsed, letter)
            continue
        }
        var salvo = Math.floor(elapsed / salvoSpacing)
        var age = elapsed - salvo * salvoSpacing
        var target = aim(path, carveProgress(elapsed), earthY)
        var origin = aim(path, salvo / salvoCount, earthY)
        var close = letter % 3 === 0 && salvo < 2
        starShot(ctx, star, target, age, letter)
        if (close)
            nearBeam(ctx, letter, age, target[0], target[1], edgeX, edgeY)
        surfaceImpact(ctx, origin, age, letter + salvo * carvings.length, close)
        if (salvo + 1 < salvoCount && age > salvoSpacing - .23)
            starCharge(ctx, star, aim(path, (salvo + 1) / salvoCount, earthY),
                       (age - salvoSpacing) * 4.8, letter)
    }
}

function cameraRecoil(time) {
    var y = 0
    for (var salvo = 0; salvo < 2; salvo++) {
        var age = time - ignition - salvo * salvoSpacing - shotTravel
        if (age < 0 || age > .65)
            continue
        var kick = smooth(0, .065, age) * (1 - smooth(.10, .65, age))
        y += kick * 8.5 * Math.cos(age * 24)
    }
    return y
}

function blackHole(ctx, x, y, radius, exposure, t, image) {
    ctx.save()
    ctx.translate(x, y)
    ctx.rotate(-.15 + .09 * Math.sin(t * .7))
    ctx.globalAlpha = exposure
    var disk = radius * 3.55
    glow(ctx, 0, 0, disk * .86, "rgba(93,37,18,.54)", "rgba(68,21,11,0)")
    ctx.beginPath()
    ctx.arc(0, 0, radius * .98, 0, tau)
    ctx.fillStyle = "#000000"
    ctx.fill()
    if (image) {
        ctx.globalCompositeOperation = "lighter"
        ctx.drawImage(image, -disk, -disk, disk * 2, disk * 2)
    }
    ctx.restore()
}

function universe(ctx, t, viewWidth, viewHeight, image) {
    var expansion = smooth(33.35, 41.05, t)
    var visible = smooth(33.35, 35.45, t) * (1 - smooth(53.5, 63.9, t))
    if (visible <= 0)
        return
    var burst = smooth(33.44, 34.28, t) * (1 - smooth(34.43, 36.3, t))
    var reach = .075 + 1.43 * Math.pow(expansion, .58)
    var aspect = 16 / 9
    var imageWidth = Math.max(viewWidth, viewHeight * aspect) * reach
    var imageHeight = imageWidth / aspect
    ctx.save()
    ctx.globalAlpha = visible * .91
    if (image) {
        ctx.globalCompositeOperation = "lighter"
        ctx.drawImage(image, -imageWidth * .5, -imageHeight * .5, imageWidth, imageHeight)
        ctx.globalCompositeOperation = "source-over"
    }
    var origin = 30 + 105 * expansion
    ctx.globalAlpha = visible * (.43 + .51 * burst)
    glow(ctx, 0, 0, origin, "rgba(150,199,255,.60)", "rgba(129,112,217,0)")
    if (burst > 0) {
        ctx.globalAlpha = burst * .74
        glow(ctx, 0, 0, 12 + burst * 20, "rgba(246,248,255,.96)", "rgba(161,184,255,0)")
        line(ctx, -90 * burst, 0, 90 * burst, 0, "rgba(172,212,255,.63)", 1)
    }
    for (var i = 0; i < stars.length; i++) {
        var s = stars[i]
        var angle = s[0] * tau
        var distance = (26 + viewWidth * (.12 + s[1] * .53)) * Math.pow(expansion, .68 + s[2])
        var x = Math.cos(angle) * distance
        var y = Math.sin(angle) * distance * .75
        ctx.globalAlpha = visible * (.22 + s[3] * .53)
        var trail = 2.5 + (1 - expansion) * 17 * s[2]
        line(ctx, x - Math.cos(angle) * trail, y - Math.sin(angle) * trail * .75,
             x, y, i % 3 ? "#c7dbff" : "#ffe0b2", .7 + s[2] * 1.1)
    }
    ctx.restore()
}

var galaxyColors = [
    { rim: "#91ceff", hot: "#d7efff", gas: "122,177,255" },
    { rim: "#ffad75", hot: "#ffe0ab", gas: "247,112,86" },
    { rim: "#ce9dff", hot: "#ffdbf7", gas: "181,117,247" }
]

function galaxyShell(ctx, x, y, size, tilt, age, visible, lane) {
    if (age <= 0 || age >= 4.45)
        return
    var theme = galaxyColors[lane]
    var spread = clamp(age / 4.45)
    var radius = size * (.17 + 2.53 * Math.pow(spread, .71))
    var strength = smooth(0, .22, age) * (1 - smooth(1.5, 4.45, age)) * visible

    ctx.save()
    ctx.translate(x, y)
    ctx.rotate(tilt)
    ctx.scale(1, .76)
    var shell = ctx.createRadialGradient(0, 0, 0, 0, 0, radius)
    shell.addColorStop(0, "rgba(" + theme.gas + ",.02)")
    shell.addColorStop(.57, "rgba(" + theme.gas + ",.05)")
    shell.addColorStop(.77, "rgba(" + theme.gas + ",.22)")
    shell.addColorStop(.89, "rgba(" + theme.gas + ",.37)")
    shell.addColorStop(1, "rgba(" + theme.gas + ",0)")
    ctx.globalAlpha = strength
    ctx.fillStyle = shell
    ctx.fillRect(-radius, -radius, radius * 2, radius * 2)

    // Broken, overlapping fronts make the gas shell look uneven as it expands.
    for (var band = 0; band < 9; band++) {
        var d = dust[(band * 5 + lane * 7) % dust.length]
        var start = band * tau / 9 + .25 * d[0]
        var span = .32 + d[1] * 1.2
        var bend = radius * (.74 + d[2] * .20)
        ctx.beginPath()
        for (var step = 0; step <= 12; step++) {
            var angle = start + span * step / 12
            var r = bend * (1 + .045 * Math.sin(angle * 12 + d[2] * 5))
            var px = Math.cos(angle) * r
            var py = Math.sin(angle) * r
            if (step === 0)
                ctx.moveTo(px, py)
            else
                ctx.lineTo(px, py)
        }
        ctx.strokeStyle = theme.rim
        ctx.lineWidth = 5.5 + d[0] * 7
        ctx.globalAlpha = strength * (.045 + d[3] * .11)
        ctx.stroke()
        ctx.strokeStyle = theme.hot
        ctx.lineWidth = 1 + d[1] * 1.75
        ctx.globalAlpha = strength * (.17 + d[2] * .28)
        ctx.stroke()
    }
    ctx.restore()
}

function galaxy(ctx, time, entry, burstAt, x, y, size, tilt, lane) {
    var visible = smooth(entry, entry + 1.45, time) * (1 - smooth(59.5, 63.5, time))
    if (visible <= 0)
        return
    var age = time - burstAt
    var shock = clamp(age / 4.05)
    var scatter = smooth(0, 3.95, age)
    var focus = smooth(-1.18, -.06, age) * (1 - smooth(0, .37, age))
    var flash = smooth(-.14, .16, age) * (1 - smooth(.22, 1.05, age))
    var theme = galaxyColors[lane]
    var palette = [theme.rim, theme.hot]
    galaxyShell(ctx, x, y, size, tilt, age, visible, lane)
    ctx.save()
    ctx.translate(x, y)
    ctx.rotate(tilt)
    ctx.scale(1, .55)
    ctx.globalAlpha = visible * (1 - scatter) * .76
    glow(ctx, 0, 0, size * 1.22, "rgba(148,169,218,.43)", "rgba(108,131,201,0)")
    for (var armIndex = 0; armIndex < 3; armIndex++) {
        ctx.beginPath()
        for (var step = 0; step <= 22; step++) {
            var fraction = step / 22
            var armAngle = armIndex * tau / 3 + fraction * 5.7 + (time - entry) * .12 + focus * .79
            var armRadius = size * (.09 + fraction * .84 + scatter * (.9 + fraction * .55))
                          * (1 - focus * .38)
            var ax = Math.cos(armAngle) * armRadius
            var ay = Math.sin(armAngle) * armRadius
            if (step === 0)
                ctx.moveTo(ax, ay)
            else
                ctx.lineTo(ax, ay)
        }
        ctx.globalAlpha = visible * (1 - scatter) * .13
        ctx.strokeStyle = palette[armIndex % 2]
        ctx.lineWidth = 9
        ctx.stroke()
    }
    for (var i = 0; i < 137; i++) {
        var s = stars[(i + lane * 31) % stars.length]
        var dist = Math.pow(s[1], 1.22)
        var arm = i % 3 * tau / 3
        var angle = arm + dist * 6.1 + (s[2] - .5) * (.29 + dist)
                    + (time - entry) * (.15 - .09 * dist) + focus * .79
        var radius = size * (dist + scatter * (.52 + .93 * s[3])) * (1 - focus * .38)
        var px = Math.cos(angle) * radius
        var py = Math.sin(angle) * radius
        ctx.globalAlpha = visible * (.22 + s[0] * .72) * (1 - smooth(.24, 1, scatter))
        ctx.fillStyle = palette[i % 2]
        var point = .85 + s[3] * 1.8
        ctx.fillRect(px, py, point, point)
    }
    ctx.restore()

    ctx.globalAlpha = visible * ((1 - scatter) * .50 + focus * .34 + flash * .49)
    glow(ctx, x, y, size * (.20 + .84 * flash), "rgba(255,242,227,.92)", "rgba(" + theme.gas + ",0)")
    if (flash > 0) {
        ctx.globalAlpha = visible * flash * .84
        line(ctx, x - size * flash * 1.75, y, x + size * flash * 1.75, y, theme.hot, 1.3)
        glow(ctx, x, y, size * (.12 + .25 * flash), "rgba(255,253,243,.94)", "rgba(" + theme.gas + ",0)")
        diamond(ctx, x, y, 3.5 + 5 * flash, "#fff7e6")
    }
    if (shock > 0 && shock < 1) {
        var radius = size * (.12 + 2.44 * Math.pow(shock, .75))
        for (var fragment = 0; fragment < 28; fragment++) {
            var ejecta = dust[(fragment + lane * 9) % dust.length]
            var bearing = ejecta[0] * tau
            var range = radius * (.62 + ejecta[1] * .52)
            var dx = Math.cos(bearing)
            var dy = Math.sin(bearing) * .75
            var length = (7 + ejecta[3] * 26) * (1 - shock)
            ctx.globalAlpha = visible * (1 - shock) * (.47 + ejecta[2] * .53)
            line(ctx, x + dx * (range - length), y + dy * (range - length),
                 x + dx * range, y + dy * range, palette[fragment % 2],
                 .85 + ejecta[3] * 1.55)
        }
    }
    ctx.globalAlpha = 1
}

function shipFlight(t, width, height) {
    var jump = smooth(66.45, 69.5, t)
    var arrive = smooth(71.45, 75.35, t)
    var coast = smooth(75.35, 93.45, t)
    var extent = Math.min(width, height * 1.8)
    return {
        x: jump * extent * .09 - arrive * extent * .31 + coast * extent * .035,
        y: -jump * height * .13 + arrive * height * .35 - coast * height * .039,
        width: extent * (.38 - .23 * jump + .17 * arrive - .025 * coast),
        bank: jump * -.24 + arrive * .20 + coast * .055,
        engine: smooth(64.5, 66.65, t) * (1 - smooth(71.5, 73.6, t)),
        arrival: arrive
    }
}

function warpSpace(ctx, t, width, height) {
    var warp = smooth(65.55, 67.5, t) * (1 - smooth(70.85, 72.8, t))
    if (warp <= 0)
        return
    var x = width * .16
    var y = -height * .18
    ctx.globalAlpha = warp
    glow(ctx, x, y, Math.min(width, height) * .53,
         "rgba(68,111,237,.5)", "rgba(29,33,109,0)")
    for (var i = 0; i < stars.length; i++) {
        var s = stars[i]
        var angle = s[0] * tau
        var depth = (s[1] + (t - 65.55) * (.63 + s[3] * .42)) % 1
        var head = .035 + Math.pow(depth, 2.35) * (1.14 + .49 * s[2])
        var tail = Math.max(.019, head - (.055 + depth * depth * .29) * warp)
        var dx = width * .79 * Math.cos(angle)
        var dy = height * .85 * Math.sin(angle)
        var fromX = x + dx * tail
        var fromY = y + dy * tail
        var toX = x + dx * head
        var toY = y + dy * head
        var trail = ctx.createLinearGradient(fromX, fromY, toX, toY)
        trail.addColorStop(0, "rgba(98,129,246,0)")
        trail.addColorStop(.68, i % 5 ? "rgba(139,185,255,.68)" : "rgba(255,206,145,.64)")
        trail.addColorStop(1, "#eefaff")
        ctx.globalAlpha = warp * (.42 + s[3] * .53) * smooth(0, .13, depth)
        line(ctx, fromX, fromY, toX, toY, trail, .8 + depth * depth * 2.9)
    }
    var fold = smooth(66.05, 66.65, t) * (1 - smooth(66.85, 67.7, t))
    ctx.globalAlpha = fold * .67
    glow(ctx, x, y, width * .26, "rgba(215,234,255,.85)", "rgba(106,151,255,0)")
    ctx.globalAlpha = 1
}

function destinationGalaxy(ctx, t, width, height, image) {
    var arrival = smooth(70.6, 74.25, t)
    if (arrival <= 0 || !image)
        return
    var cruise = smooth(74.25, 93.8, t)
    var imageWidth = Math.max(width, height * 16 / 9) * (1.035 + .085 * (1 - cruise))
    var imageHeight = imageWidth * 9 / 16
    ctx.globalAlpha = arrival * (1 - smooth(93.7, 95.9, t))
    ctx.drawImage(image, -imageWidth * .5 + width * .012 * (1 - cruise),
                  -imageHeight * .5 - height * .013 * (1 - cruise), imageWidth, imageHeight)
    ctx.globalAlpha = 1
}

function drawStarship(ctx, t, ship, image) {
    var reveal = smooth(63.5, 65.38, t) * (1 - smooth(93.65, 95.85, t))
    if (reveal <= 0 || !image)
        return
    var height = ship.width / Starship.aspect
    ctx.save()
    ctx.translate(ship.x, ship.y)
    ctx.rotate(ship.bank)
    for (var i = 0; i < Starship.engines.length; i++) {
        var nozzle = Starship.engines[i]
        var x = (nozzle[0] - .5) * ship.width
        var y = (nozzle[1] - .5) * height
        var activity = ship.engine * (.87 + .13 * Math.sin(t * 11 + i))
        ctx.globalAlpha = reveal * activity
        glow(ctx, x, y, ship.width * .29, "rgba(105,169,255,.56)", "rgba(46,68,227,0)")
        var tail = ctx.createLinearGradient(x - ship.width * .62, y + height * .49, x, y)
        tail.addColorStop(0, "rgba(64,113,250,0)")
        tail.addColorStop(.82, "rgba(90,145,255,.56)")
        tail.addColorStop(1, "#d0efff")
        line(ctx, x - ship.width * .62, y + height * .49, x, y, tail, 1 + activity * 5)
    }
    ctx.globalAlpha = reveal
    ctx.drawImage(image, -ship.width * .5, -height * .5, ship.width, height)
    for (var j = 0; j < Starship.engines.length; j++) {
        var engine = Starship.engines[j]
        var engineX = (engine[0] - .5) * ship.width
        var engineY = (engine[1] - .5) * height
        ctx.globalAlpha = reveal * (.16 + ship.engine * .73)
        glow(ctx, engineX, engineY, ship.width * (.033 + ship.engine * .089),
             "rgba(170,217,255,.92)", "rgba(81,132,255,0)")
    }
    ctx.restore()
}

function shipFragment(ctx, p, index, t, x, y, color, ship) {
    var point = Starship.points[index]
    var morph = smooth(60.7 + p.flare * .69, 63.92 + p.drift * .8, t)
    var alpha = 1 - smooth(63.65 + p.flare * .20, 65.45, t)
    if (alpha <= 0)
        return
    var dx = (point[0] - .5) * ship.width
    var dy = (point[1] - .5) * ship.width / Starship.aspect
    var arc = Math.sin(morph * Math.PI)
    var px = mix(x, ship.x + dx, morph) + (p.scatter - .5) * 71 * arc
    var py = mix(y, ship.y + dy, morph) - (21 + p.drift * 70) * arc
    if (arc > .03) {
        ctx.globalAlpha = alpha * arc * .46
        line(ctx, px - (p.scatter - .5) * 22, py + 12 * arc, px, py, "#b5deff", 1.2)
    }
    titlePixel(ctx, px, py, mix(10.8, 2.5 + p.flare * 2, morph), color, alpha, morph > .54)
}

function draw(ctx, width, height, t, cycle, plates) {
    var scale = Math.min(width / 880, height / 630)
    var colors = palettes[cycle % palettes.length]
    var approach = smooth(6.2, 10.7, t) * (1 - smooth(15.1, 19.4, t))
    var revealFracture = smooth(15.06, 17.7, t) * (1 - smooth(19.18, 21.05, t))
    var lensScale = scale * (1 + .23 * approach - .20 * revealFracture)
    var centerShift = smooth(26, 32, t) * (1 - smooth(95.91, cycleLength, t))
    var centerX = width * .5
    var centerY = height * (.655 - .045 * approach - .084 * revealFracture - .155 * centerShift)
                  + scale * cameraRecoil(t)
    var holeApproach = smooth(25.15, 30.3, t)
    var holeOpacity = smooth(25.15, 27.2, t) * (1 - smooth(33.0, 35.1, t))
    var holeX = mix(465, 0, holeApproach)
    var holeY = mix(-177, 0, holeApproach)
    var horizon = (17 + holeApproach * 51) * (1 - .72 * smooth(32.95, 34.5, t))
    background(ctx, width, height, t, centerX + holeX * lensScale, centerY + holeY * lensScale,
               horizon * lensScale * holeOpacity)
    ctx.save()
    ctx.translate(centerX, centerY)
    ctx.scale(lensScale, lensScale)
    var viewWidth = width / lensScale
    var viewHeight = height / lensScale
    var ship = shipFlight(t, viewWidth, viewHeight)
    var edgeX = width / (2 * lensScale) + 90
    var edgeY = height * .65 / lensScale + 100

    comet(ctx, t, .3, 2.7, true, "#9aeaff", -236)
    comet(ctx, t, 2.1, 2.4, false, "#e5b2ff", -162)
    comet(ctx, t, 22.1, 2.7, false, "#d1ecff", -229)
    comet(ctx, t, 25.2, 2.45, true, "#ffcbeb", -252)
    meteorShower(ctx, t, .55, 1.45, 1, edgeX)
    meteorShower(ctx, t, 19.65, 1.85, -1, edgeX)
    moonTransit(ctx, t, edgeX)

    var intro = smooth(.25, 2.4, t)
    var finale = smooth(21.15, 23.1, t) * (1 - smooth(25.85, 27.6, t))
    var rings = intro * (1 - smooth(3.9, 4.85, t)) + finale
    orbit(ctx, 264, t, colors[1], rings * .53, false)
    pulse(ctx, t, 3.65, 1.85, 516, colors[0])
    pulse(ctx, t, 4.15, 2.1, 580, colors[1])
    pulse(ctx, t, 21.5, 2.35, 480, colors[0])
    pulse(ctx, t, 22.0, 2.5, 566, colors[2])

    var arrival = smooth(5.1, 8.5, t)
    var split = .27 * smooth(15.16, 15.86, t) + .73 * smooth(15.26, 18.75, t)
    var earthFade = arrival * (1 - smooth(17.6, 20.65, t))
    var earthY = mix(345, 10, arrival)
    var radius = mix(105, 181, arrival) + 12 * approach
    var lifted = smooth(17.35, 18.55, t)
    var carved = carveProgress(t - ignition)
    var etched = carvings.map(function() { return carved })
    if (earthFade > .003)
        earth(ctx, earthY, radius, t, etched, split, earthFade, lifted, plates.earth)

    constellationLines(ctx, t)
    barrage(ctx, t, earthY, edgeX, edgeY)

    fractureDebris(ctx, t, earthY, radius)

    if (holeOpacity > 0)
        blackHole(ctx, holeX, holeY, horizon, holeOpacity, t, plates.hole)
    universe(ctx, t, viewWidth, viewHeight, plates.nebula)
    meteorShower(ctx, t, 43.1, 2.05, 1, edgeX)
    meteorShower(ctx, t, 54.7, 1.65, -1, edgeX)
    galaxy(ctx, t, 47.0, 53.1, -edgeX * .55, -104, 83, -.31, 0)
    galaxy(ctx, t, 47.6, 55.25, edgeX * .55, -118, 77, .32, 1)
    galaxy(ctx, t, 48.3, 57.25, edgeX * .41, 133, 62, -.48, 2)
    warpSpace(ctx, t, viewWidth, viewHeight)
    destinationGalaxy(ctx, t, viewWidth, viewHeight, plates.destination)
    drawStarship(ctx, t, ship, plates.starship)

    for (var j = 0; j < pixels.length; j++) {
        var p = pixels[j]
        var color = colors[Math.min(2, Math.floor(p.letter * 3 / 7))]
        var homeX = p.x * 12.8
        var homeY = p.y * 12.8
        if (t < 4.1) {
            var reveal = smooth(.35 + .034 * (p.x + 20), 1.25 + .036 * (p.x + 20), t)
            if (reveal > 0)
                titlePixel(ctx, homeX, homeY + (1 - reveal) * (32 + p.scatter * 25),
                           10.8, color, reveal, Math.abs(p.x - (t - 2.5) * 46 + 20) < 1.8)
        } else if (t < 16.2) {
            var launch = smooth(4.1 + p.flare * .19, 5.45 + p.flare * .27, t)
            var settle = smooth(5.12 + p.drift * .2, 7.55 + p.flare * .43, t)
            var angle = Math.atan2(homeY * 2.4, homeX) + (p.turn - .5) * 1.63
            var farX = homeX + Math.cos(angle) * (94 + p.scatter * 234)
            var farY = homeY + Math.sin(angle) * (65 + p.drift * 125) - 44
            var target = constellation(p, t)
            var x = mix(mix(homeX, farX, launch), target[0], settle)
            var y = mix(mix(homeY, farY, launch), target[1], settle)
            var starlight = smooth(.16, .8, launch)
            var alpha = 1 - smooth(12.25 + p.flare, 15.5 + p.flare * .68, t)
            var streak = Math.sin(Math.PI * launch) * (1 - settle)
            if (streak > .08) {
                ctx.globalAlpha = streak * .56
                var length = 7 + p.drift * 21
                line(ctx, x - Math.cos(angle) * length, y - Math.sin(angle) * length,
                     x, y, color, p.leader ? 2.6 : 1.2)
                ctx.globalAlpha = 1
            }
            if (launch < .82)
                titlePixel(ctx, x, y, mix(10.8, 3, launch), color, 1 - starlight, false)
            if (starlight > 0 && alpha > 0) {
                var aligned = smooth(7.2, 8.05, t)
                ctx.globalAlpha = starlight * alpha * (p.leader ? 1 : .34 + .36 * p.flare + .22 * aligned)
                if (p.leader)
                    glow(ctx, x, y, 22, "rgba(130,200,255,.46)", "rgba(100,167,255,0)")
                diamond(ctx, x, y, p.leader ? 6.5 + Math.sin(t * 6 + j) : 1.6 + 2.1 * p.flare,
                        p.leader ? "#eafaff" : color)
                ctx.globalAlpha = 1
            }
        } else if (t >= 17.35 && t < 28.45) {
            var flight = smooth(17.35 + p.drift * .52, 20.8 + (p.x + 20) * .025, t)
            if (flight <= 0)
                continue
            var sourceX = p.x * carveCell
            var sourceY = p.y * carveCell
            var half = sourceY > crackY(sourceX) ? 1 : -1
            var pose = halfPose(split, half)
            var cos = Math.cos(pose.angle)
            var sin = Math.sin(pose.angle)
            var liftX = pose.x + sourceX * cos - sourceY * sin
            var liftY = earthY + pose.y + sourceX * sin + sourceY * cos
            var arc = Math.sin(Math.PI * flight)
            var x = mix(liftX, homeX, flight) + arc * (p.scatter - .5) * 310
            var y = mix(liftY, homeY, flight) + arc * ((p.turn - .5) * 149 - 105)
            var alpha = smooth(0, .105, flight)
            var shine = Math.abs(p.x - (t - 22.4) * 29 + 20) < 1.85
                     || Math.abs(p.x - (25.82 - t) * 32 + 20) < 1.55
            if (arc > .09) {
                ctx.globalAlpha = arc * .43 * alpha
                line(ctx, x + (p.scatter - .5) * 45, y + 13 * arc, x, y, color, 1.8)
                ctx.globalAlpha = arc * alpha
                diamond(ctx, x, y, 3 + 3 * p.flare, "#e8faff")
            }
            titlePixel(ctx, x, y, mix(4.2, 10.8, flight), color, alpha, shine)
        } else if (t >= 28.45 && t < 33.2) {
            // Distant pixels spiral farther before vanishing over the event horizon.
            var distance = Math.sqrt(homeX * homeX + homeY * homeY)
            var pullStart = 28.45 + distance * .004 + p.flare * .30
            var pull = smooth(pullStart, 31.55 + distance * .005 + p.drift * .29, t)
            var dx = homeX - holeX
            var dy = homeY - holeY
            var turn = pull * (2.4 + p.turn * 1.2)
            var x = holeX + (dx * Math.cos(turn) - dy * Math.sin(turn)) * (1 - pull)
            var y = holeY + (dx * Math.sin(turn) + dy * Math.cos(turn)) * (1 - pull)
            var radial = Math.sqrt((x - holeX) * (x - holeX) + (y - holeY) * (y - holeY))
            var alpha = mix(1, smooth(horizon * .19, horizon * .77, radial), pull)
                        * (1 - smooth(.78, 1, pull))
            if (pull > .025 && alpha > .01) {
                ctx.globalAlpha = alpha * .55 * Math.sin(pull * Math.PI)
                line(ctx, x + (y - holeY) * .21, y - (x - holeX) * .21, x, y, "#ffbf83", 1.6)
                ctx.globalAlpha = 1
            }
            if (alpha > .01)
                titlePixel(ctx, x, y, mix(10.8, 2, pull), pull > .42 ? "#ffd4a9" : color, alpha, false)
        } else if (t >= 60.7) {
            shipFragment(ctx, p, j, t, homeX, homeY, color, ship)
        } else if (t >= 37.4) {
            var gather = smooth(37.4 + p.flare * 1.4, 41.2 + p.drift * .45, t)
            var visible = smooth(37.4 + p.flare * 1.4, 38.9 + p.flare, t)
            if (visible <= 0)
                continue
            var angle = p.turn * tau + (1 - gather) * 1.4
            var distance = (1 - gather) * (120 + p.scatter * 325)
            var x = mix(Math.cos(angle) * distance, homeX, gather)
            var y = mix(Math.sin(angle) * distance * .65, homeY, gather)
            var shine = Math.abs(p.x - (t - 42.1) * 35 + 20) < 1.8
            titlePixel(ctx, x, y, mix(2.3, 10.8, gather), color, visible, shine)
        }
    }

    orbit(ctx, 264, t, colors[1], rings * .40, true)
    ctx.restore()
}
