if (!process.argv[2]) { throw new Error('Supply a local transcript path as the first argument'); }
const fs = require('fs');
const readline = require('readline');
const rl = readline.createInterface({
    input: fs.createReadStream(process.argv[2])
});
rl.on('line', (line) => {
    if (line.includes('gcc') || line.includes('clang') || line.includes('SiriBootstrap.c')) {
        console.log(line);
    }
});
