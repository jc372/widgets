.pragma library

var cycleLength = 49
var restPhase = 44
var tau = Math.PI * 2
var carveCell = 7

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

function earth(ctx, y, radius, t, progress, split, fade, lifted, image) {
    ctx.save()
    ctx.translate(0, y)
    ctx.globalAlpha = fade
    glow(ctx, -radius * .34, -radius * .17, radius * 1.47,
         "rgba(49,107,185,.15)", "rgba(29,68,150,0)")
    var distance = split * 78
    var halves = split > 0 ? [-1, 1] : [0]
    for (var i = 0; i < halves.length; i++) {
        var half = halves[i]
        ctx.save()
        ctx.translate(half * distance * .22, half * distance)
        if (half) {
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
        var crack = smooth(14.15, 15.25, t)
        if (crack > 0) {
            ctx.globalAlpha = fade * (.65 + .35 * Math.sin(crack * Math.PI))
            ctx.beginPath()
            crackPath(ctx, radius, crack)
            ctx.strokeStyle = "rgba(126,38,9,.72)"
            ctx.lineWidth = 25
            ctx.stroke()
            ctx.strokeStyle = "#e76b2c"
            ctx.lineWidth = 9
            ctx.stroke()
            ctx.strokeStyle = "#fff0a1"
            ctx.lineWidth = 2.8
            ctx.stroke()
        }
        ctx.restore()
    }
    ctx.restore()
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
    var x = (p.letter - 3) * 89
    var y = -260 + Math.abs(p.letter - 3) * 21
    var bob = Math.sin(t * 1.5 + p.letter) * 3
    if (p.leader)
        return [x, y + bob]
    return [x + (p.scatter - .5) * 107, y + (p.drift - .5) * 103 + bob]
}

function beam(ctx, star, x, y, energy) {
    ctx.globalAlpha = energy * .23
    line(ctx, star[0], star[1], x, y, "#779fff", 10)
    ctx.globalAlpha = energy * .68
    line(ctx, star[0], star[1], x, y, "#d2f3ff", 2.4)
    ctx.globalAlpha = energy
    glow(ctx, x, y, 23, "rgba(255,181,80,.70)", "rgba(255,106,29,0)")
    diamond(ctx, x, y, 4.5, "#fff4d8")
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

function nearBeam(ctx, letter, time, impactX, impactY, edgeX, edgeY) {
    var arrival = time > 1.16 ? time - 1.16 : time
    if (arrival < 0 || arrival > .96)
        return

    var cameraX = (letter === 0 ? -1 : letter === 3 ? .58 : 1) * edgeX
    var cameraY = (letter === 0 ? -.48 : letter === 3 ? -1.15 : -.32) * edgeY
    var head = smooth(0, .32, arrival)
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

    // Each pulse carries a moving head and a tight, warm impact bloom.
    if (head < 1) {
        glow(ctx, toX, toY, 9 + farWidth * .55, "rgba(227,247,255,.64)", "rgba(103,179,255,0)")
    } else {
        var hit = 1 - smooth(.34, .72, arrival)
        ctx.globalAlpha = hit * .88
        glow(ctx, impactX, impactY, 73, "rgba(255,187,92,.87)", "rgba(251,112,45,0)")
        line(ctx, impactX - 46 * hit, impactY, impactX + 46 * hit, impactY,
             "rgba(255,229,177,.68)", 1.5)
        var flight = clamp((arrival - .32) / .49)
        for (var i = 0; i < 12; i++) {
            var speck = dust[i + letter]
            var angle = speck[0] * tau
            var distance = flight * (15 + speck[1] * 56)
            ctx.globalAlpha = (1 - flight) * opacity * (.55 + speck[2] * .45)
            var x = impactX + Math.cos(angle) * distance
            var y = impactY + Math.sin(angle) * distance * .7
            line(ctx, x, y, x - Math.cos(angle) * 7, y - Math.sin(angle) * 5, "#ffc477", 1.5)
        }
    }
    ctx.globalAlpha = 1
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
    var visible = smooth(33.35, 35.45, t) * (1 - smooth(46.15, 48.85, t))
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

function draw(ctx, width, height, t, cycle, plates) {
    var scale = Math.min(width / 880, height / 630)
    var colors = palettes[cycle % palettes.length]
    var approach = smooth(6.2, 10.7, t) * (1 - smooth(15.1, 19.4, t))
    var tracking = smooth(8.7, 9.65, t) * (1 - smooth(11.85, 12.7, t))
    var lensScale = scale * (1 + .23 * approach)
    var centerShift = smooth(26, 32, t) * (1 - smooth(47.5, 49, t))
    var centerX = width * .5 + scale * tracking * 2.8 * Math.sin(t * 26)
    var centerY = height * (.655 - .045 * approach - .155 * centerShift)
                  + scale * tracking * 1.7 * Math.sin(t * 39)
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
    var edgeX = width / (2 * lensScale) + 90
    var edgeY = height * .65 / lensScale + 100

    comet(ctx, t, .3, 2.7, true, "#9aeaff", -236)
    comet(ctx, t, 2.1, 2.4, false, "#e5b2ff", -162)
    comet(ctx, t, 22.1, 2.7, false, "#d1ecff", -229)
    comet(ctx, t, 25.2, 2.45, true, "#ffcbeb", -252)

    var intro = smooth(.25, 2.4, t)
    var finale = smooth(21.15, 23.1, t) * (1 - smooth(25.85, 27.6, t))
    var rings = intro * (1 - smooth(3.9, 4.85, t)) + finale
    orbit(ctx, 264, t, colors[1], rings * .53, false)
    pulse(ctx, t, 3.65, 1.85, 516, colors[0])
    pulse(ctx, t, 4.15, 2.1, 580, colors[1])
    pulse(ctx, t, 21.5, 2.35, 480, colors[0])
    pulse(ctx, t, 22.0, 2.5, 566, colors[2])

    var arrival = smooth(5.1, 8.5, t)
    var split = smooth(15.17, 18.6, t)
    var earthFade = arrival * (1 - smooth(17.6, 20.65, t))
    var earthY = mix(345, 10, arrival)
    var radius = mix(105, 181, arrival) + 12 * approach
    var lifted = smooth(17.35, 18.55, t)
    var etched = carvings.map(function(_, i) {
        return clamp((t - 9.15 - i * .12) / 2.65)
    })
    if (earthFade > .003)
        earth(ctx, earthY, radius, t, etched, split, earthFade, lifted, plates.earth)

    // The stars settle first. The bright star above each glyph traces its pixels.
    for (var letter = 0; letter < carvings.length; letter++) {
        var path = carvings[letter]
        var lead = path[Math.floor(path.length / 2)]
        var star = constellation(lead, t)
        var charge = smooth(8.1 + letter * .12, 9.15 + letter * .12, t)
        if (t > 8.1 && etched[letter] < 1 && charge > 0) {
            var step = etched[letter] * path.length
            var hit = path[Math.min(path.length - 1, Math.floor(step))]
            var last = path[Math.max(0, Math.floor(step) - 1)]
            var travel = smooth(0, .55, step % 1)
            var aimX = mix(last.x, hit.x, travel) * carveCell
            var aimY = earthY + mix(last.y, hit.y, travel) * carveCell
            if (step > 0) {
                var energy = (.8 + .2 * Math.sin(t * 25 + letter)) * (1 - smooth(.94, 1, etched[letter]))
                beam(ctx, star, aimX, aimY, energy)
                // Three volleys pass the near plane before converging with the distant shafts.
                if (letter === 0 || letter === 3 || letter === 6)
                    nearBeam(ctx, letter, t - 9.15 - letter * .12, aimX, aimY, edgeX, edgeY)
            } else {
                ctx.globalAlpha = charge * .68
                line(ctx, star[0], star[1], mix(star[0], aimX, .13 + .26 * charge),
                     mix(star[1], aimY, .13 + .26 * charge), "#abecff", 1.5)
                ctx.globalAlpha = 1
            }
        }
    }

    var debris = smooth(14.65, 15.95, t) * (1 - smooth(17.45, 19.6, t))
    if (debris > 0) {
        var release = clamp((t - 14.7) / 4.7)
        for (var d = 0; d < dust.length; d++) {
            var speck = dust[d]
            var dx = (speck[0] - .5) * (radius * 1.8 + 410 * release)
            var dy = earthY + crackY(dx) + (speck[1] - .5) * (17 + 270 * release)
            ctx.globalAlpha = debris * (.38 + speck[2] * .55)
            diamond(ctx, dx, dy, 1.3 + speck[3] * 3.7, d % 2 ? "#ffb972" : "#fff0ba")
        }
        ctx.globalAlpha = 1
    }

    if (holeOpacity > 0)
        blackHole(ctx, holeX, holeY, horizon, holeOpacity, t, plates.hole)
    universe(ctx, t, width / lensScale, height / lensScale, plates.nebula)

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
                ctx.globalAlpha = starlight * alpha * (p.leader ? 1 : .31 + .29 * p.flare)
                if (p.leader)
                    glow(ctx, x, y, 22, "rgba(130,200,255,.46)", "rgba(100,167,255,0)")
                diamond(ctx, x, y, p.leader ? 6.5 + Math.sin(t * 6 + j) : 1.3 + 2.1 * p.flare,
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
            var liftX = sourceX + half * split * 78 * .22
            var liftY = earthY + sourceY + half * split * 78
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
        } else if (t >= 37.4) {
            var gather = smooth(37.4 + p.flare * 1.4, 41.2 + p.drift * .45, t)
            var visible = smooth(37.4 + p.flare * 1.4, 38.9 + p.flare, t)
                          * (1 - smooth(46.25 + p.drift * .37, 48.75, t))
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
