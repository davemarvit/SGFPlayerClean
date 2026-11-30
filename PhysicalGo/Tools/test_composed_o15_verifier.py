#!/usr/bin/env python3
"""Mutation controls against a real completed journal, not hand-built receipts."""
import argparse
import copy
import hashlib
import json
from pathlib import Path

from verify_composed_o15 import verify, InvalidCampaign


def run(rows):
    baseline = verify(rows)
    checks = []

    def corrupt(name, change, expected):
        mutated = copy.deepcopy(rows)
        change(mutated)
        try:
            verify(mutated)
        except InvalidCampaign as error:
            assert expected.lower() in str(error).lower(), (name, str(error), expected)
            checks.append({'mutation':name,'rejected':str(error)})
        else:
            raise AssertionError('Verifier accepted mutation: '+name)

    def event(items, name):
        return next(r for r in items if r.get('operation') == name)

    def native(items):
        return next(r for r in items if 'native' in r)['native']

    def light(items):
        return next(c for r in items for c in r.get('host',{}).get('commands',[]) if c['command']=='SYNTHETIC_LIGHT')

    corrupt('logical history',lambda rs:native(rs)['state']['moves'].__setitem__(0,99),'logical history')
    corrupt('wrong clock turn',lambda rs:native(rs)['state']['timing'].__setitem__('blackToPlay',False),'clock turn')
    corrupt('invalid camera clearance',lambda rs:light(rs)['cameraEvidence'].__setitem__('handObstructed',True),'unknown/hand/unaligned')
    corrupt('old light frame',lambda rs:light(rs)['cameraEvidence']['frame'].__setitem__('capturedAtUptime',light(rs)['now']-.60001),'capture uptime')
    corrupt('expired light request',lambda rs:light(rs)['acceptedRequest'].__setitem__('expiresAtUnix',light(rs)['wall']),'request expiry')
    corrupt('foreign camera scope',lambda rs:light(rs)['cameraEvidence']['frame'].__setitem__('streamEpoch','foreign'),'another camera scope')
    corrupt('obsolete light revision',lambda rs:light(rs).__setitem__('requestSequence',-1),'obsolete revision')
    corrupt('late callback accepted',lambda rs:event(rs,'late_prior_host_feedback')['injection']['lateFeedback'].__setitem__('accepted',True),'regained authority')
    corrupt('fake barrier entry',lambda rs:event(rs,'old_read_released')['injection'].__setitem__('entered',False),'entry/release/completion')
    corrupt('two witnesses only',lambda rs:event(rs,'fresh_placement_witness_2')['native']['state'].__setitem__('pendingPlacement',False),'three fresh scoped dark witnesses')
    corrupt('weak placement',lambda rs:event(rs,'low_confidence_placement_0')['native']['state'].__setitem__('pendingPlacement',False),'placement')
    corrupt('duplicate cue',lambda rs:event(rs,'fresh_placement_witness_1')['native']['state'].__setitem__('cueCount',2),'indication repeated')
    corrupt('transport hash mismatch',lambda rs:native(rs).__setitem__('frozenStatusSHA256','invalid'),'byte hash mismatch')
    corrupt('missing final OFF',lambda rs:rs.__setitem__(slice(None),[r for r in rs if r.get('operation')!='final_shutdown']),'shutdown receipt')
    corrupt('missing restart coverage',lambda rs:event(rs,'blocked_read_camera_restart').__setitem__('operation','unrelated'),'stages missing')
    # Change both copies and the hash, so transport consistency alone cannot
    # catch expired optical proof. The independent source deadline must do it.
    def expired_cue(rs):
        row = next(r for r in rs if r.get('native',{}).get('state',{}).get('cueCount') == 1)
        reply = row['native'];status = json.loads(reply['statusJSON'])
        status['opticalEvidence']['expiresAtUnix'] = row['wall']
        raw=json.dumps(status)
        reply.update(statusJSON=raw,statusAfterJSON=raw,consumedStatusJSON=raw,
                     frozenStatusSHA256=hashlib.sha256(raw.encode()).hexdigest())
        reply['state']['cueEvents'][-1]['statusJSON']=raw
    corrupt('expired cue proof',expired_cue,'expired optical evidence')
    def foreign_publisher(rs):
        c=light(rs);c['producer']='foreign';c['acceptedRequest']['producer']='foreign'
    corrupt('self-consistent foreign producer',foreign_publisher,'not emitted by the native producer')
    def renewed_capture(rs):
        c=light(rs);c['cameraEvidence']['frame']['capturedAtUptime']=c['now']-.01
    corrupt('laundered fresh camera timestamp',renewed_capture,'differs from native broker publication')
    corrupt('paused clock advances',lambda rs:event(rs,'standby')['native']['state'].__setitem__('blackElapsed',2133.3),'independently accumulated')
    corrupt('OFF flag with powered motors',lambda rs:event(rs,'final_shutdown')['shutdownReceipt']['final_status'].__setitem__('motorBusPowered',True),'structured synthetic full-OFF')
    corrupt('OFF receipt predates shutdown',lambda rs:event(rs,'final_shutdown')['shutdownReceipt']['controller_off'].__setitem__('off_since_unix',0),'synthetic full-OFF')
    def after_shutdown(rs):
        rs.append({'operation':'post_shutdown','host':{'commands':[copy.deepcopy(light(rs))]}})
    corrupt('light after shutdown',after_shutdown,'Light after final shutdown')
    def cells_override(rs):
        r=event(rs,'fresh_placement_witness_3');r['nativeInput']['cells']=['empty']*361
        paired=next(x for x in rs if x.get('operation')=='native_input' and x['nativeInput']['id']==r['nativeInput']['id'])
        paired['nativeInput']['cells']=['empty']*361
    corrupt('placement with incompatible board override',cells_override,'three fresh scoped dark witnesses')
    def hidden_light(rs):
        index=next(i for i,r in enumerate(rs) if r.get('operation')=='final_shutdown')
        rs.insert(index,{'operation':'injection_only','host':{'commands':[{'command':'SYNTHETIC_LIGHT'}]}})
    corrupt('unaudited injection-only light',hidden_light,'accepted point request')
    def changed_metadata(rs):
        reply=event(rs,'hold_old_native_frame')['native'];m=json.loads(reply['brokerSafetyJSON'])
        m['publishedAtUnix']+=.00001;raw=json.dumps(m)
        reply.update(brokerSafetyJSON=raw,brokerSafetySHA256=hashlib.sha256(raw.encode()).hexdigest())
    corrupt('republished camera identity',changed_metadata,'altered evidence')
    def wrong_cue_target(rs):
        r=next(r for r in rs if r.get('native',{}).get('state',{}).get('cueCount')==1)
        r['native']['state']['cueEvents'][-1]['target']['row']=9
    corrupt('wrong actual cue callback target',wrong_cue_target,'Target moved')
    def reset_initial_clocks(rs):
        for r in rs:
            if 'native' not in r:continue
            s=r['native']['state'];s['timing']['blackSeconds']-=2133.188979874132
            s['blackElapsed']-=2133.188979874132;s['timing']['whiteSeconds']=0;s['whiteElapsed']=0
    corrupt('uniform reset of saved clocks',reset_initial_clocks,'Initial synthetic clocks')
    return {'baseline':baseline,'negativeControls':checks,'count':len(checks),'physicalValidation':False}


def main():
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument('journal',type=Path)
    parser.add_argument('--output',type=Path)
    args=parser.parse_args()
    result=run([json.loads(line) for line in args.journal.read_text().splitlines() if line.strip()])
    if args.output:
        args.output.write_text(json.dumps(result,indent=2)+'\n')
    print(f"PASS {result['count']} independent journal mutation controls")


if __name__=='__main__':
    main()
