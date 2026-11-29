#!/usr/bin/env python3
"""Inventory and execute bounded, offline guidance regression partitions.

Never opens the app, camera or serial controller. A passing partition is not a
physical acceptance result or proof that every historical recording was replayed.
"""
import argparse
import hashlib
import importlib.util
import json
import os
from pathlib import Path
import re
import signal
import subprocess
import sys
import time


REPO = Path(__file__).resolve().parents[2]
DEFAULT_MANIFEST = REPO / 'PhysicalGo/Experiments/GuidanceCoordinator/corpus-manifest.json'


def digest(path):
    value = hashlib.sha256()
    with path.open('rb') as stream:
        for block in iter(lambda: stream.read(1024 * 1024), b''):
            value.update(block)
    return value.hexdigest()


def rooted(root, relative):
    path = (root / relative).resolve()
    if Path(relative).is_absolute() or not path.is_relative_to(root.resolve()):
        raise ValueError('Input escapes its declared root: ' + relative)
    return path


def input_record(item, roots):
    root = roots.get(item['root'])
    result = {**item, 'files': []}
    if root is None:
        return {**result, 'status': 'missing-root'}
    path = rooted(root, item['path'])
    if not path.exists():
        return {**result, 'status': 'missing'}
    files = sorted(p for p in path.rglob('*') if p.is_file()) if path.is_dir() else [path]
    for file in files:
        if not file.resolve().is_relative_to(root.resolve()):
            raise ValueError('Symlink escapes input root: ' + str(file))
        result['files'].append({'path': str(file.relative_to(root)), 'bytes': file.stat().st_size,
                                'sha256': digest(file)})
    result['status'] = 'present' if files else 'empty'
    if item.get('expectedSHA256') and (len(result['files']) != 1 or result['files'][0]['sha256'] != item['expectedSHA256']):
        result['status'] = 'hash-mismatch'
    return result


def source_identity(repo):
    # Includes untracked new coordinator/test sources while implementation is in
    # progress. Runtime image archives are separately pinned in input records.
    files = []
    for relative in ('PhysicalGo/Sources', 'PhysicalGo/Tests', 'PhysicalGo/scripts', 'SGFPlayerClean/Models'):
        files.extend(p for p in (repo / relative).rglob('*') if p.is_file() and p.suffix in ('.swift', '.py'))
    files.extend([repo / 'PhysicalGo/build.py'])
    hashes = {str(p.relative_to(repo)): digest(p) for p in sorted(set(files))}
    return {'gitCommit': subprocess.check_output(['git', 'rev-parse', 'HEAD'], cwd=repo, text=True).strip(),
            'sourceSHA256': hashlib.sha256(json.dumps(hashes, sort_keys=True).encode()).hexdigest(),
            'files': hashes}


def registered_suites(repo):
    path = repo / 'PhysicalGo/scripts/test_suites.py'
    spec = importlib.util.spec_from_file_location('campaign_test_suites', path)
    module = importlib.util.module_from_spec(spec)
    sys.modules[spec.name] = module
    spec.loader.exec_module(module)
    return module.SUITES


def validate_manifest(manifest, registry):
    if manifest.get('schemaVersion') != 1 or not manifest.get('cases'):
        raise ValueError('Unsupported or empty campaign manifest')
    identifiers = set()
    for case in manifest['cases']:
        if case['id'] in identifiers:
            raise ValueError('Duplicate case: ' + case['id'])
        identifiers.add(case['id'])
        if case['group'] not in manifest['groups'] or not case['suites']:
            raise ValueError('Unknown group or empty suites: ' + case['id'])
        if any(not re.fullmatch('[a-z0-9-]+', suite) for suite in case['suites']):
            raise ValueError('Invalid suite flag for ' + case['id'])
        for field in ('layer', 'expected', 'limits', 'issues', 'inputs'):
            if field not in case:
                raise ValueError('Missing ' + field + ' for ' + case['id'])


def completion(log, suites, returncode):
    started = re.findall(r'^Running --([a-z0-9-]+)$', log, re.M)
    summaries = re.findall(r'^(\d+)/(\d+) suites passed$', log, re.M)
    failed_rows = re.findall(r'^Failed: (.+)$', log, re.M)
    failed = failed_rows[-1].split(', ') if failed_rows else []
    complete = (len(started) == len(suites) and set(started) == set(suites)
                and len(summaries) == 1 and int(summaries[0][1]) == len(suites)
                and set(failed).issubset(suites)
                and int(summaries[0][0]) == len(suites) - len(failed)
                and ((returncode == 0 and not failed) or (returncode != 0 and bool(failed))))
    if not complete:
        return {'status': 'inconclusive', 'reason': 'Missing, inconsistent or incomplete suite execution evidence',
                'suiteResults': {name: 'inconclusive' for name in suites}}
    return {'status': 'failed' if failed else 'passed',
            'suiteResults': {name: 'failed' if name in failed else 'passed' for name in suites}}


def write_json(path, value):
    path.write_text(json.dumps(value, indent=2) + '\n')


def run_partition(command, cwd, environment, log, timeout):
    # A timed-out builder can have compiler/test descendants. Retire this offline
    # process group rather than leaving work running after an inconclusive result.
    with log.open('w') as stream:
        process = subprocess.Popen(command, cwd=cwd, env=environment, stdout=stream,
                                   stderr=subprocess.STDOUT, start_new_session=True)
        try:
            return process.wait(timeout=timeout)
        except (subprocess.TimeoutExpired, KeyboardInterrupt):
            try:
                os.killpg(process.pid, signal.SIGTERM)
                process.wait(timeout=5)
            except (ProcessLookupError, subprocess.TimeoutExpired):
                try:
                    os.killpg(process.pid, signal.SIGKILL)
                except ProcessLookupError:
                    pass
                process.wait()
            raise


def self_test():
    good = 'Running --one\nRunning --two\n2/2 suites passed\n'
    assert completion(good, ['one', 'two'], 0)['status'] == 'passed'
    assert completion(good, ['one', 'two'], 1)['status'] == 'inconclusive'
    assert completion('Running --one\n1/1 suites passed\n', ['one', 'two'], 0)['status'] == 'inconclusive'
    assert completion(good.replace('--two', '--one'), ['one', 'two'], 0)['status'] == 'inconclusive'
    bad = 'Running --one\nRunning --two\n1/2 suites passed\nFailed: two\n'
    assert completion(bad, ['one', 'two'], 1)['suiteResults'] == {'one': 'passed', 'two': 'failed'}
    assert completion(bad, ['one', 'two'], 0)['status'] == 'inconclusive'
    assert completion(good + '1/2 suites passed\n', ['one', 'two'], 0)['status'] == 'inconclusive'
    try:
        rooted(Path('/tmp/campaign'), '../outside')
    except ValueError:
        pass
    else:
        raise AssertionError('Path traversal accepted')
    assert input_record({'root': 'absent', 'path': 'x'}, {})['status'] == 'missing-root'
    print('PASS 9 campaign reporting checks; no builds or hardware')


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--repo', type=Path, default=REPO)
    parser.add_argument('--manifest', type=Path, default=DEFAULT_MANIFEST)
    parser.add_argument('--host-root', type=Path)
    parser.add_argument('--work-root', type=Path)
    parser.add_argument('--issue-register', type=Path)
    parser.add_argument('--output', type=Path)
    parser.add_argument('--group', action='append', default=[])
    parser.add_argument('--run', action='store_true', help='Execute selected native suite groups serially')
    parser.add_argument('--debug-tests', action='store_true', help='Explicitly recorded override; do not use for performance acceptance')
    parser.add_argument('--timeout', type=float, default=3600)
    parser.add_argument('--self-test', action='store_true')
    args = parser.parse_args()
    if args.self_test:
        self_test()
        return 0
    if args.output is None:
        parser.error('--output is required')
    repo, output = args.repo.expanduser().resolve(), args.output.expanduser().resolve()
    if output.exists() or output.is_relative_to(repo):
        parser.error('Output must be a new folder outside the repository')
    manifest = json.loads(args.manifest.read_text())
    registry = registered_suites(repo)
    validate_manifest(manifest, registry)
    groups = args.group or list(manifest['groups'])
    if len(set(groups)) != len(groups) or set(groups) - set(manifest['groups']):
        parser.error('Groups must be distinct registered campaign groups')
    roots = {'repo': repo, 'host': args.host_root, 'work': args.work_root}
    roots = {k: v.expanduser().resolve() if v else None for k, v in roots.items()}
    output.mkdir(parents=True)
    cases = [case for case in manifest['cases'] if case['group'] in groups]
    inputs = {case['id']: [input_record(item, roots) for item in case['inputs']] for case in cases}
    unavailable = {key: [item['path'] for item in values if item['status'] == 'hash-mismatch' or
                        (item['status'] != 'present' and item.get('required', True))]
                   for key, values in inputs.items()}
    unregistered = {case['id']: sorted(set(case['suites']) - set(registry)) for case in cases}
    identity = source_identity(repo)
    inventory = {'schemaVersion': 1, 'mode': 'run' if args.run else 'inventory-only',
                 'manifestSHA256': digest(args.manifest), 'sourceBefore': identity,
                 'roots': {k: str(v) if v else None for k, v in roots.items()},
                 'cases': cases, 'inputs': inputs, 'missingRequired': {k: v for k, v in unavailable.items() if v},
                 'unregisteredSuites': {k: v for k, v in unregistered.items() if v},
                 'coverageGaps': manifest['coverageGaps'], 'debugTests': args.debug_tests}
    if args.issue_register:
        text = args.issue_register.read_text()
        open_issues = sorted(set(re.findall(r'^- \[ \] \*\*(PG-\d+[ab]?)\b', text, re.M)))
        mapped = set(issue for case in cases for issue in case['issues'])
        inventory['issueCoverage'] = {'registerSHA256': digest(args.issue_register), 'openIssues': open_issues,
                                     'mappedOpenIssues': sorted(set(open_issues) & mapped),
                                     'unmappedOpenIssues': sorted(set(open_issues) - mapped),
                                     'meaning': 'Mapping is test relevance, never issue closure; unmapped issues remain explicit gaps.'}
    write_json(output / 'inventory.json', inventory)
    results = []
    for group in groups:
        selected = [case for case in cases if case['group'] == group]
        suites = sorted(set(name for case in selected for name in case['suites']))
        command = [sys.executable, str(repo / 'PhysicalGo/build.py'), *['--' + name for name in suites]]
        if args.debug_tests:
            command.append('--debug-tests')
        result = {'group': group, 'cases': [case['id'] for case in selected], 'command': command,
                  'status': 'not-run', 'suiteResults': {name: 'not-run' for name in suites}}
        if any(unavailable[case['id']] for case in selected):
            result['status'] = 'blocked-missing-input'
        elif any(unregistered[case['id']] for case in selected):
            result['status'] = 'blocked-unregistered-suite'
        elif args.run:
            log = output / (group + '.log')
            start = time.monotonic()
            environment = {**os.environ, 'PHYSICAL_GO_REPLAY_REPORT': str(output / (group + '-observations.json'))}
            if roots.get('host'):
                environment['PHYSICAL_GO_HOST_FAULT_STATUS_FIXTURES'] = str(roots['host'] / 'Firmware/Host tests/Fixtures/GameplayContract/FaultStatus')
            try:
                returncode = run_partition(command, repo, environment, log, args.timeout)
                result.update(completion(log.read_text(errors='replace'), suites, returncode))
                result['exitCode'] = returncode
            except subprocess.TimeoutExpired:
                result.update(status='inconclusive', reason='Campaign command exceeded timeout')
            result.update(seconds=time.monotonic() - start, log=str(log), logSHA256=digest(log))
        results.append(result)
        write_json(output / 'progress.json', results)
    after = source_identity(repo)
    drift = identity['sourceSHA256'] != after['sourceSHA256']
    inputs_after = {case['id']: [input_record(item, roots) for item in case['inputs']] for case in cases}
    input_drift = inputs != inputs_after
    by_group = {result['group']: result for result in results}
    case_results = []
    for case in cases:
        group_result = by_group[case['group']]
        suite_results = {name: group_result['suiteResults'][name] for name in case['suites']}
        case_results.append({'id': case['id'], 'issues': case['issues'], 'layer': case['layer'],
                             'status': 'passed' if args.run and not drift and not input_drift and
                             all(value == 'passed' for value in suite_results.values()) else
                             group_result['status'] if not drift and not input_drift else 'inconclusive-input-change',
                             'suiteResults': suite_results, 'limits': case['limits']})
    report = {'schemaVersion': 1, 'status': 'inventory-only' if not args.run else
              'passed' if not drift and not input_drift and all(row['status'] == 'passed' for row in results) else 'failed-or-incomplete',
              'sourceChangedDuringCampaign': drift, 'sourceAfter': after, 'groups': results,
              'inputsChangedDuringCampaign': input_drift, 'cases': case_results,
              'physicalValidation': False, 'allHistoricalFailuresCovered': False,
              'coverageGaps': manifest['coverageGaps']}
    write_json(output / 'results.json', report)
    print(report['status'].upper() + ': ' + str(output), flush=True)
    return 0 if report['status'] in ('inventory-only', 'passed') else 1


if __name__ == '__main__':
    raise SystemExit(main())
