const express = require('express');
const { spawn } = require('child_process');
const path = require('path');
const app = express();
const port = 3000;
const osuDir = process.env.OSU_DIR || '/app/osu';

app.use(express.json());

let currentProcess = null;

function spawnRenderer(command, args, options = {}) {
    return spawn(command, args, { ...options, detached: true });
}

function terminateRenderer(child) {
    if (!child) return;
    try {
        process.kill(-child.pid, 'SIGTERM');
    } catch (_) {
        child.kill('SIGTERM');
    }
    setTimeout(() => {
        if (currentProcess !== child) return;
        try {
            process.kill(-child.pid, 'SIGKILL');
        } catch (_) {
            child.kill('SIGKILL');
        }
    }, 5000).unref();
}

app.post('/api/record', (req, res) => {
    if (currentProcess) {
        return res.status(400).json({ error: 'A recording is already in progress' });
    }

    const { beatmap, difficulty, difficulty_index, speed, ruleset, skin, mods, resolution, fps, clip_start, clip_duration } = req.body;
    if (!beatmap) {
        return res.status(400).json({ error: 'Beatmap name or path is required' });
    }

    const args = [beatmap];
    if (difficulty) args.push(difficulty);
    if (difficulty_index) args.push('--difficulty-index', difficulty_index.toString());
    if (speed) {
        args.push('--speed');
        args.push(speed.toString());
    }
    if (ruleset !== undefined && ruleset !== '') {
        args.push('--ruleset');
        args.push(ruleset.toString());
    }
    if (skin) {
        args.push('--skin');
        args.push(skin);
    }
    if (mods) {
        args.push('--mods');
        args.push(mods);
    }
    if (resolution) {
        args.push('--resolution');
        args.push(resolution.toString());
    }
    if (fps) {
        args.push('--fps');
        args.push(fps.toString());
    }
    if (clip_start) args.push('--clip-start', clip_start.toString());
    if (clip_duration) args.push('--clip-duration', clip_duration.toString());

    console.log('Running ./record_headless.sh with args:', args);
    currentProcess = spawnRenderer('./record_headless.sh', args, { cwd: osuDir });

    currentProcess.stdout.on('data', (data) => {
        console.log(`stdout: ${data}`);
    });

    currentProcess.stderr.on('data', (data) => {
        console.error(`stderr: ${data}`);
    });

    currentProcess.on('close', (code) => {
        console.log(`Child process exited with code ${code}`);
        currentProcess = null;
    });

    res.json({ message: 'Recording started!' });
});

app.post('/api/record_sync', (req, res) => {
    if (currentProcess) {
        return res.status(400).json({ error: 'A recording is already in progress' });
    }

    const { beatmap, difficulty, difficulty_index, speed, ruleset, skin, mods, resolution, fps, clip_start, clip_duration } = req.body;
    if (!beatmap) {
        return res.status(400).json({ error: 'Beatmap name or path is required' });
    }

    const args = [beatmap];
    if (difficulty) args.push(difficulty);
    if (difficulty_index) args.push('--difficulty-index', difficulty_index.toString());
    if (speed) {
        args.push('--speed');
        args.push(speed.toString());
    }
    if (ruleset !== undefined && ruleset !== '') {
        args.push('--ruleset');
        args.push(ruleset.toString());
    }
    if (skin) {
        args.push('--skin');
        args.push(skin);
    }
    if (mods) {
        args.push('--mods');
        args.push(mods);
    }
    if (resolution) {
        args.push('--resolution');
        args.push(resolution.toString());
    }
    if (fps) {
        args.push('--fps');
        args.push(fps.toString());
    }
    if (clip_start) args.push('--clip-start', clip_start.toString());
    if (clip_duration) args.push('--clip-duration', clip_duration.toString());

    console.log('Running ./record_headless.sh (sync) with args:', args);
    currentProcess = spawnRenderer('./record_headless.sh', args, { cwd: osuDir });

    currentProcess.stdout.on('data', (data) => {
        console.log(`stdout: ${data}`);
    });

    currentProcess.stderr.on('data', (data) => {
        console.error(`stderr: ${data}`);
    });

    currentProcess.on('close', (code) => {
        console.log(`Child process exited with code ${code}`);
        currentProcess = null;
        if (code === 0) {
            res.sendFile(path.join(osuDir, 'output_headless.mp4'));
        } else {
            res.status(500).json({ error: 'Recording failed' });
        }
    });
});

app.get('/api/status', (req, res) => {
    res.json({ isRecording: currentProcess !== null });
});

app.post('/api/cancel', (req, res) => {
    if (!currentProcess) return res.status(404).json({ error: 'No active job' });
    terminateRenderer(currentProcess);
    res.json({ cancelled: true });
});

app.post('/api/inspect', (req, res) => {
    if (currentProcess) return res.status(409).json({ error: 'The renderer is busy' });
    const { beatmap } = req.body;
    if (!beatmap) return res.status(400).json({ error: 'Beatmap path is required' });

    const args = [
        '-a', 'dotnet', '/app/osu/osu!.dll', '--render', beatmap,
        '--inspect-difficulties', '--debug-client-id=98'
    ];
    let stdout = '';
    let stderr = '';
    currentProcess = spawnRenderer('xvfb-run', args, { cwd: osuDir });
    currentProcess.stdout.on('data', data => { stdout += data.toString(); });
    currentProcess.stderr.on('data', data => { stderr += data.toString(); });
    currentProcess.on('close', code => {
        currentProcess = null;
        if (code !== 0) return res.status(500).json({ error: stderr || 'Inspection failed' });
        const match = stdout.match(/DIFFICULTIES_JSON_START\s*([\s\S]*?)\s*DIFFICULTIES_JSON_END/);
        if (!match) return res.status(500).json({ error: 'Inspection produced no difficulty data' });
        try {
            res.json({ difficulties: JSON.parse(match[1]) });
        } catch (error) {
            res.status(500).json({ error: `Invalid inspection output: ${error.message}` });
        }
    });
});

app.listen(port, '0.0.0.0', () => {
    console.log(`GUI backend listening on http://0.0.0.0:${port}`);
});
