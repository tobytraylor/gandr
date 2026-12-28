"""Delivery cases point at canonical Learning sources, never another App copy."""
from pathlib import Path
import hashlib,json,shutil
ROOT=Path(__file__).resolve().parents[1]
CASES={
 'sync-signals':(['website/snippets/Counter.gsx'],['--root','Counter']),
 'async-loading':(['examples/async/LoadingErrored.gsx','examples/async/Parallel.gsx','examples/async/signal-capabilities.goose'],['--async-view','--functions','Parallel.gsx','--support','signal-capabilities.goose','--support-namespace','async_signal_model_support']),
 'server-call':(['examples/server_functions/RecordParametersComponent.gsx','examples/server_functions/RecordParameters.gsx','examples/server_functions/RecordParametersServer.gsx','examples/server_functions/capabilities.goose'],['--async-view','--functions','RecordParameters.gsx','--server-functions','RecordParametersServer.gsx','--support','capabilities.goose','--support-namespace','server_function_model_support']),
 'action':(['examples/actions/Optimistic.gsx','examples/actions/OptimisticFunctions.gsx','examples/actions/OptimisticServer.gsx','examples/actions/OptimisticBackend.goose'],['--actions','--functions','OptimisticFunctions.gsx','--server-functions','OptimisticServer.gsx','--support','OptimisticBackend.goose','--support-namespace','optimistic_action_model_support']),
}
def prepare(destination):
    destination=Path(destination);destination.mkdir(parents=True,exist_ok=False)
    origins={}
    for name,(paths,flags) in CASES.items():
        case=destination/name;case.mkdir()
        for path in paths:
            shutil.copy2(ROOT/path,case/Path(path).name)
            origins[name+'/'+Path(path).name]={'source':path,'sha256':hashlib.sha256((ROOT/path).read_bytes()).hexdigest()}
        (case/'arguments').write_bytes(b'\0'.join(v.encode() for v in [Path(paths[0]).name,*flags])+b'\0')
        shutil.copy2(ROOT/'tests/fixtures/sdk-references'/(name+'.goose.in'),case/'probe.goose.in')
    shutil.copy2(ROOT/'tests/sdk_reference_runner.sh',destination/'run.sh')
    (destination/'sources.json').write_text(json.dumps(origins,indent=2)+'\n')
    return origins
