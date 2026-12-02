if (!process.argv[2]) { throw new Error('Supply a local transcript path as the first argument'); }
const fs = require('fs');
const readline = require('readline');
const rl = readline.createInterface({
    input: fs.createReadStream(process.argv[2])
});
rl.on('line', (line) => {
    if (line.includes('SiriBootstrap.dylib') && (line.includes('clang') || line.includes('gcc') || line.includes('build'))) {
        try {
            const obj = JSON.parse(line);
            if (obj.tool_calls) {
                for (let tc of obj.tool_calls) {
                    if (tc.args && tc.args.CommandLine && tc.args.CommandLine.includes('SiriBootstrap.dylib')) {
                        console.log('Step:', obj.step_index, tc.args.CommandLine);
                    }
                }
            }
        } catch(e) {}
    }
});
