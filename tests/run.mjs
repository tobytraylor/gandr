import { spawnSync } from 'node:child_process';

// Website preparation no longer builds test-only binaries. Prepare them once
// when a suite actually consumes them; direct builder commands still work.
const fixtureBuilders = new Map([
  ['tests/solid.mjs', 'scripts/build-solid.py'],
  ['tests/solid_examples.mjs', 'scripts/build-solid.py'],
  ['tests/keyed.mjs', 'scripts/build-keyed.py'],
  ['tests/streams.mjs', 'scripts/build-streams.py'],
  ['tests/tasks.mjs', 'scripts/build-tasks.py'],
  ['tests/regions.mjs', 'scripts/build-regions.py'],
  ['tests/async_compiler.mjs', 'scripts/build-async.py'],
  ['tests/async_signals.mjs', 'scripts/build-async-signals.py'],
  ['tests/server_functions.mjs', 'scripts/build-server-functions.py'],
  ['tests/record_functions.mjs', 'scripts/build-record-functions.py'],
  ['tests/effect_cleanup.mjs', 'scripts/build-core-examples.py'],
  ['tests/string_record_values.mjs', 'scripts/build-core-examples.py'],
  ['tests/fragments.mjs', 'scripts/build-core-examples.py'],
  ['tests/core_examples.mjs', 'scripts/build-core-examples.py'],
]);
const preparedFixtures = new Set();
function runCheck(command, argv, options) {
  const builder = command === 'node' ? fixtureBuilders.get(argv[0]) : undefined;
  if (builder && !preparedFixtures.has(builder)) {
    const result = spawnSync('python3', [builder], {...options,
      env: {...process.env, ...options?.env, GANDR_WEBSITE_ARTIFACTS_ONLY: '0'}});
    if (result.error || result.status !== 0) return result;
    preparedFixtures.add(builder);
    if (builder === 'scripts/build-solid.py') preparedFixtures.add('scripts/build-keyed.py');
  }
  const result = spawnSync(command, argv, options);
  if (command === 'python3' && result.status === 0 && !result.error) preparedFixtures.add(argv[0]);
  return result;
}

const args = process.argv.slice(2);
function uniqueChecks(checks){
  const seen=new Set();
  return checks.filter(check=>{const key=JSON.stringify(check);if(seen.has(key))return false;seen.add(key);return true;});
}
if(args.length>1){console.error('Select one focused test group per invocation; no tests were run.');process.exit(2);}
const releaseCoreChecks={
  '--shared-app-state-only':[['python3',['tests/shared_app_state.py']],['python3',['tests/shared_app_state.py','--sync']]],
  '--compiler-guides-only':[['scripts/gsxc',['--help']],['python3',['tests/compiler_guides.py']],['python3',['tests/compiler_guide_generation.py']]],
  '--server-function-flush-only':[['python3',['tests/server_function_flush.py']]],
  '--lifecycle-callbacks-only':[['python3',['tests/lifecycle_flush_callbacks.py']],['python3',['tests/lifecycle_profile_controls.py']]],
  '--action-flush-only':[['python3',['tests/action_flush.py']]],
  '--server-function-flush-http-only':[['python3',['tests/server_function_flush_http.py']]],
  '--server-two-errored-only':[['python3',['tests/server_two_errored.py']]],
  '--route-capacity-only':[['python3',['tests/route_capacity.py']]],
  '--query-codecs-only':[['python3',['tests/router_query.py']],['python3',['tests/router_query_bounds.py']]],
  '--project-json-diagnostics-only':[['python3',['tests/project_json_diagnostics.py']]],
  '--new-from-example-only':[['python3',['tests/new_from_example.py']]],
  '--callback-diagnostics-only':[['python3',['tests/callback_diagnostics.py']]],
  '--draft-diagnostics-only':[['python3',['tests/draft_diagnostics.py']]],
  '--async-type-feedback-only':[['python3',['tests/async_type_feedback.py']]],
  '--compound-multiply-only':[['python3',['tests/compound_multiply.py']]],
  '--helper-call-locations-only':[['python3',['tests/imported_helper_call_locations.py']]],
  '--event-assignment-locations-only':[['python3',['tests/event_assignment_locations.py']]],
  '--reactive-diagnostics-only':[['python3',['tests/reactive_diagnostic_locations.py']],['python3',['tests/diagnostic_context.py']],['python3',['tests/lsp_diagnostic_provenance.py']],['python3',['tests/diagnostic_guides.py']]],
  '--state-frames-only':[['python3',['tests/state_frames.py']],['node',['tests/state_frame_bridge.mjs']]],
  '--typed-signals-only':[['python3',['tests/typed_signals.py']]],
  '--async-typed-locals-only':[['python3',['tests/async_typed_locals.py']]],
  '--async-division-only':[['python3',['tests/async_division.py']]],
  '--async-else-if-only':[['python3',['tests/async_else_if.py']]],
  '--async-loop-bounds-only':[['python3',['tests/async_loop_bounds.py']]],
  '--server-continuations-only':[['python3',['tests/b004_continue_protocol.py']]],
  '--async-record-compound-only':[['python3',['tests/async_record_compound.py']]],
  '--async-mutable-updates-only':[['python3',['tests/async_mutable_updates.py']]],
  '--async-mutable-enum-only':[['python3',['tests/async_mutable_enum.py']]],
  '--async-mutable-enum-record-only':[['python3',['tests/async_mutable_enum_record.py']]],
  '--static-loading-fallback-only':[['python3',['tests/static_loading_fallback.py']]],
  '--static-loading-props-only':[['python3',['tests/static_loading_props.py']]],
  '--static-loading-children-only':[['python3',['tests/static_loading_children.py']]],
  '--signed-i64-literals-only':[['python3',['tests/signed_i64_literals.py']]],
  '--wrapped-conditional-memo-only':[['python3',['tests/wrapped_conditional_memo.py']]],
  '--untracked-conditional-memo-only':[['python3',['tests/untracked_conditional_memo.py']]],
  '--logical-conditional-memo-only':[['python3',['tests/logical_conditional_memo.py']]],
  '--keyed-membership-only':[['python3',['tests/keyed_membership.py']]],
  '--collection-flush-scopes-only':[['python3',['tests/collection_flush_scopes.py']]],
  '--row-state-only':[['python3',['tests/row_state.py']]],
  '--async-collection-rows-only':[['python3',['tests/async_collection_rows.py']]],
  '--output-lifetimes-only':[['python3',['tests/output_lifetimes.py']]],
  '--dynamic-task-children-only':[['python3',['tests/dynamic_task_children.py']]],
  '--async-view-effect-helpers-only':[['python3',['tests/async_view_effect_helpers.py']]],
  '--async-view-string-effects-only':[['python3',['tests/async_view_string_effects.py']]],
  '--async-view-cleanup-only':[['python3',['tests/async_view_cleanup.py']]],
  '--number-input-only':[['python3',['tests/number_input.py']],['node',['tests/number_input_browser.mjs']],['node',['tests/number_input_async_browser.mjs']]],
  '--ref-focus-reentry-only':[['python3',['tests/ref_focus_reentry.py']]],
  '--ref-blur-only':[['python3',['tests/ref_blur.py']]],
  '--resumable-ref-assets-only':[['python3',['tests/resumable_ref_assets.py']]],
  '--ref-focus-writes-only':[['python3',['tests/ref_focus_writes.py']]],
  '--action-text-prefix-only':[['python3',['tests/action_text_prefix.py']],['python3',['tests/optimistic_action_prefix_rejection.py']]],
  '--optimistic-actions-only':[['python3',['tests/optimistic_action_reconciliation.py']],['python3',['tests/optimistic_action_prefix_rejection.py']]],
  '--solid-example-catalog-only':[['python3',['tests/solid_example_catalog.py']]],
  '--foreign-enum-view-only':[['python3',['tests/async_foreign_enum_view.py']]],
  '--computed-keys-only':[['python3',['tests/computed_keyed_keys.py']],['python3',['tests/nested_keyed.py']]],
  '--selected-record-only':[['python3',['tests/selected_record_projection.py']],['python3',['tests/collection_selected_projection.py']]],
};
const addedChecks={
  '--build-hash-only':[['python3',['tests/build_hash.py']],['python3',['tests/site_dependency_cache.py']]],
  '--test-runner-only':[['node',['tests/test_runner_selectors.mjs']]],
  '--learn-examples-only':[['python3',['tests/learn_curriculum.py']],['python3',['scripts/refresh-learn-example-inventory.py','--check']],['python3',['tests/learn_example_projects.py']],['python3',['tests/learn_example_downloads.py']]],
  '--sdk-project-root-only':[['python3',['scripts/package-tool-dist.py']],['python3',['tests/sdk_project_root.py']]],
  '--sdk-authoring-pack-only':[['python3',['scripts/package-tool-dist.py']],['python3',['tests/sdk_authoring_pack.py']]],
  '--release-examples-only':[['python3',['scripts/package-tool-dist.py']],['python3',['tests/release_examples.py']]],
  '--sdk-readiness-only':[['python3',['scripts/package-tool-dist.py']],['python3',['tests/sdk_authoring_pack.py']],['python3',['tests/release_examples.py']],['python3',['tests/tool_dist_manifest.py']],['python3',['tests/sdk_project_root.py']]],
  ...releaseCoreChecks,
  '--record-rpc-round-trip-only':[['python3',['tests/server_record_round_trip.py']]],
  '--direct-helper-imports-only':[['python3',['tests/direct_helper_import_diagnostics.py']],['python3',['tests/lsp_direct_helper_imports.py']]],
  '--imported-package-identities-only':[['python3',['tests/imported_package_identity_guides.py']],['python3',['tests/imported_package_identity_locations.py']]],
  '--imported-helper-graphs-only':[['python3',['tests/imported_helper_graph_guides.py']]],
  '--imported-helper-imports-only':[['python3',['tests/imported_helper_import_guides.py']]],
  '--imported-text-signatures-only':[['python3',['tests/imported_text_signature_guides.py']]],
  '--imported-helper-literals-only':[['python3',['tests/imported_helper_body_literals.py']],['python3',['tests/imported_helper_body_guide_examples.py']]],
  '--imported-package-guides-only':[['python3',['tests/imported_module_package_guides.py']],['python3',['tests/imported_package_guide_examples.py']]],
  '--imported-boundary-guides-only':[['python3',['tests/imported_helper_boundary_guides.py']],['python3',['tests/imported_boundary_guide_examples.py']]],
  '--imported-record-guides-only':[['python3',['tests/imported_record_diagnostic_guides.py']],['python3',['tests/imported_record_guide_examples.py']]],
  '--imported-parameter-names-only':[['python3',['tests/imported_parameter_names.py']]],
  '--scalar-enum-signals-only':[['python3',['tests/async_scalar_enum_view.py']]],
  '--lsp-imported-record-fields-only':[['scripts/gsxc',['--help']],['python3',['tests/lsp_imported_record_fields.py']],['python3',['tests/lsp_imported_record_field_completion.py']]],
  '--lsp-multiple-diagnostics-only':[['python3',['tests/lsp_multiple_props.py']],['python3',['tests/lsp_multiple_diagnostics.py']]],
  '--foreign-enum-records-only':[['python3',['tests/async_foreign_enum_records.py']]],
  '--empty-imported-enum-only':[['python3',['tests/empty_imported_enum.py']]],
  '--imported-type-declarations-only':[['python3',['tests/imported_type_redeclarations.py']]],
  '--imported-enum-members-only':[['python3',['tests/imported_enum_members.py']]],
  '--async-enum-fields-only':[['python3',['tests/async_enum_record_fields.py']]],
  '--async-enum-fields-view-only':[['python3',['tests/async_enum_fields_view.py']],['python3',['tests/server_enum_record_signature_rejection.py']],['python3',['tests/server_private_record_constructors.py']]],
  '--import-boundary-guards-only':[['python3',['tests/unknown_imported_record_diagnostic.py']],['python3',['tests/server_private_record_constructors.py']]],
  '--lsp-record-completion-only':[['scripts/gsxc',['--help']],['python3',['tests/lsp_imported_completion.py']],['python3',['tests/lsp_imported_record_completion.py']],['python3',['tests/lsp_imported_record_completion_privacy.py']]],
  '--lsp-imported-records-only':[['python3',['tests/lsp_imported_records.py']],['python3',['tests/lsp_imported_record_profiles.py']]],
  '--imported-enum-record-only':[['python3',['tests/imported_enum_record.py']]],
  '--nested-imported-results-only':[['python3',['tests/async_nested_imported_results.py']],['python3',['tests/async_nested_imported_view.py']]],
  '--sync-scalar-imports-only':[['python3',['tests/async_sync_imported_scalar.py']]],
  '--sync-helper-diagnostics-only':[['python3',['tests/sync_record_helper_rejection.py']]],
  '--server-nested-signature-only':[['python3',['tests/server_nested_signature_rejection.py']]],
  '--nested-imported-arguments-only':[['python3',['tests/async_nested_imported_arguments.py']]],
  '--keyed-text-keys-only':[['python3',['tests/keyed_text_keys.py']]],
  '--async-memo-selector-only':[['python3',['tests/b006_memo_selector.py']]],
  '--async-view-flush-only':[['python3',['tests/async_view_flush.py']]],
  '--async-callback-flush-only':[['python3',['tests/async_callback_flush.py']],['python3',['tests/async_callback_retire.py']]],
  '--async-many-arguments-only':[['python3',['tests/async_many_arguments.py']]],
  '--async-record-parameters-only':[['python3',['tests/async_record_parameters.py']]],
  '--async-record-mutation-only':[['python3',['tests/async_record_mutation.py']]],
  '--show-boundaries-only':[['python3',['tests/show_loading.py']],['python3',['tests/show_errored.py']],['python3',['tests/show_reveal.py']]],
  '--dev-css-swap-only':[['node',['tests/dev_css_swap.mjs']]],
  '--event-notifications-only':[['python3',['tests/event_notifications.py']]],
  '--async-diagnostics-site-only':[['node',['tests/async_diagnostic_locations_site.mjs']]],
  '--async-diagnostics-only':[['python3',['tests/async_diagnostic_locations.py']]],
  '--async-submit-only':[['python3',['scripts/build-async-submit.py']],['node',['tests/async_submit_browser.mjs']]],
  '--async-keyboard-only':[['python3',['scripts/build-async-keyboard.py']],['python3',['tests/async_keyboard_controls.py']],['node',['tests/async_keyboard_browser.mjs']]],
  '--async-helpers-only':[['python3',['tests/async_helpers_cli.py']],['python3',['scripts/build-async-helpers.py']],['node',['tests/async_helpers_browser.mjs']]],
  '--async-focus-only':[['python3',['scripts/build-async-focus.py']],['node',['tests/async_focus_browser.mjs']]],
  '--installed-runtime-only':[['python3',['scripts/package-tool-dist.py']],['python3',['tests/installed_async_runtime.py']]],
  '--async-constants-only':[['python3',['scripts/build-async-constants.py']],['node',['tests/async_constants_browser.mjs']]],
  '--resident-compiler-only':[['python3',['tests/compiler_service.py']]],
  '--on-demand-dev-only':[['node',['tests/on_demand_dev.mjs']]],
  '--native-watch-only':[['python3',['scripts/package-tool-dist.py']],['python3',['tests/native_watch_cli.py']],['python3',['tests/site_gsx_cache.py']],['node',['tests/native_watch.mjs']]],
  '--static-html-only':[['python3',['tests/static_html.py']]],
  '--route-prerender-only':[['python3',['tests/route_prerender.py']],['node',['tests/route_prerender_browser.mjs']]],
  '--lsp-only':[['python3',['tests/lsp.py']],['python3',['tests/lsp_symbols.py']],['python3',['tests/lsp_formatting.py']],['node',['editors/vscode/lsp.test.cjs']]],
  '--standalone-docs-only':[['python3',['tests/standalone_docs.py']]],
  '--interactive-scaffold-only':[['python3',['tests/interactive_scaffold.py']]],
  '--prompts-only':[['python3',['tests/prompts.py']]],
  '--database-mutations-only':[['python3',['extensions/db/check_mutations.py']],['python3',['extensions/db/check_async.py']]],
  '--server-enums-only':[['python3',['tests/server_enums.py']]],
  '--transitive-helpers-only':[['python3',['tests/module_source_loading.py']],['python3',['tests/module_transitive.py']]],
  '--diagnostic-guides-only':[['python3',['tests/diagnostic_context.py']],['python3',['tests/diagnostic_guides.py']]],
  '--sdk-manifest-only':[['python3',['tests/tool_dist_manifest.py']]],
  '--community-primitives-only':[['python3',['tests/community_dependencies.py']]],
  '--async-frame-layout-only':[['python3',['tests/async_frame_layout.py']]],
  '--stream-boundaries-only':[['python3',['scripts/build-stream-loading-http.py']],['python3',['scripts/build-stream-reveal.py','--verify']],['python3',['tests/stream_loading_dependencies.py']],['node',['tests/streaming_fallback.mjs']],['node',['tests/stream_loading_http.mjs','--no-build']]],
  '--nested-children-only':[['python3',['tests/nested_children.py']],['node',['tests/nested_children_browser.mjs','--fixture']]],
  '--stream-fallback-only':[['node',['tests/streaming_fallback.mjs']]],
  '--async-capacity-only':[['python3',['tests/async_capacity.py']],['node',['tests/async_capacity_browser.mjs']]],
  '--async-record-args-only':[['python3',['scripts/build-async-record-args.py']]],
  '--stream-transport-only':[['python3',['tests/stream_transport.py']]],
  '--http-policy-only':[['node',['-e',"require('node:fs').mkdirSync('build/http-policy',{recursive:true})"]],['scripts/goose',['build','--debug','-o','build/http-policy/policy-check','tests/http_policy.goose']],['build/http-policy/policy-check',[]],['python3',['tests/stream_transport.py']]],
  '--transport-contexts-only':[['node',['-e',"require('node:fs').mkdirSync('build/transport-contexts',{recursive:true})"]],['scripts/goose',['build','--debug','-o','build/transport-contexts/probe','tests/transport_contexts/main.goose']],['build/transport-contexts/probe',[]]],
  '--owner-loops-only':[['python3',['tests/owner_loops.py']]],
  '--application-workers-only':[['python3',['tests/application_workers.py']],['python3',['tests/route_prerender.py','--workers']]],
  '--owner-gzip-only':[['python3',['tests/owner_gzip.py']]],
  '--precompressed-responses-only':[['python3',['tests/precompressed_responses.py']]],
  '--keepalive-only':[['python3',['tests/keepalive.py']]],
  '--gathered-output-only':[['python3',['tests/gathered_output.py']]],
  '--stream-output-only':[['python3',['scripts/build-streaming-http.py']],['node',['tests/stream_output.mjs']],['node',['tests/streaming_http.mjs','--no-build']]],
  '--conditional-classes-only':[['python3',['tests/conditional_classes.py']],['node',['tests/core_examples.mjs','--native-only']]],
  '--ui-primitives-only':[['python3',['extensions/ui/tests/check.py']],['node',['extensions/ui/tests/browser.mjs']]],
  '--route-preload-only':[['node',['tests/route_preload.mjs']],['node',['tests/route_preload_browser.mjs']]],
  '--source-navigation-only':[['node',['tests/source_components_lexer.mjs']],['node',['tests/source_components_browser.mjs']]],
  '--cli-output-only':[['python3',['tests/cli_output.py']]],
  '--consumer-build-only':[['python3',['tests/consumer_plan.py']],['python3',['tests/consumer_build.py']],['node',['tests/consumer_build_browser.mjs']]],
};
const selectedChecks = args.length===1
  ? (args[0]==='--release-core-only' ? Object.values(releaseCoreChecks).flat() : addedChecks[args[0]])
  : undefined;
if(selectedChecks){
  for(const[command,argv]of uniqueChecks(selectedChecks)){const r=runCheck(command,argv,{stdio:'inherit'});if(r.error)throw r.error;if(r.status!==0)process.exit(r.status??1);}process.exit(0);
}
if(args.length===1&&args[0]==='--route-layouts-only'){const r=runCheck('python3',['tests/route_layouts.py'],{stdio:'inherit'});if(r.error)throw r.error;process.exit(r.status??1);}
if(args.length===1&&args[0]==='--children-only'){const result=runCheck('python3',['tests/children_slots.py'],{stdio:'inherit'});if(result.error)throw result.error;process.exit(result.status??1);}
if(args.length===1&&args[0]==='--core-increments-only') {
 for(const[cmd,argv]of [['node',['tests/effect_cleanup.mjs']],['python3',['tests/conditional_memo.py']],['node',['tests/string_record_values.mjs']],['node',['tests/fragments.mjs']],['python3',['tests/children_slots.py']]]) {
  const result=runCheck(cmd,argv,{stdio:'inherit'});if(result.error)throw result.error;if(result.status!==0)process.exit(result.status??1);
 }process.exit(0);
}

if(args.length===1&&args[0]==='--branch-dependencies-only'){const r=runCheck('python3',['tests/branch_dependencies.py'],{stdio:'inherit'});if(r.error)throw r.error;process.exit(r.status??1);}
if(args.length===1&&args[0]==='--actions-only'){
 for(const[command,argv]of [['python3',['tests/actions.py']],['node',['tests/actions.mjs']],['python3',['tests/actions_cli.py']]]){const r=runCheck(command,argv,{stdio:'inherit'});if(r.error)throw r.error;if(r.status!==0)process.exit(r.status??1);}process.exit(0);
}
if(args.length===1&&args[0]==='--forms-only'){
 for(const[command,argv]of [['python3',['tests/forms.py']],['node',['tests/forms.mjs']]]){const r=runCheck(command,argv,{stdio:'inherit'});if(r.error)throw r.error;if(r.status!==0)process.exit(r.status??1);}process.exit(0);
}

if(args.length===1&&args[0]==='--nested-errors-only'){
 for(const[command,argv]of [['python3',['tests/nested_errors.py']],['python3',['tests/nested_errors_variants.py']],['node',['tests/nested_errors.mjs']],['python3',['tests/nested_errors_cli.py']]]){const r=runCheck(command,argv,{stdio:'inherit'});if(r.error)throw r.error;if(r.status!==0)process.exit(r.status??1);}process.exit(0);
}
if(args.length===1&&args[0]==='--text-only') {
 for(const[command,argv]of [['python3',['tests/text_values.py']],['node',['tests/text_values.mjs']],['python3',['tests/text_arguments.py']],['node',['tests/text_arguments.mjs']],['python3',['tests/text_cli.py']]]) {
  const r=runCheck(command,argv,{stdio:'inherit'});if(r.error)throw r.error;if(r.status!==0)process.exit(r.status??1);
 }process.exit(0);
}
if(args.length===1&&args[0]==='--server-boundaries-only') {
  for(const[command,argv]of [
    ...['loading','errored','reveal','dashboard'].map(profile=>['python3',['tests/server_boundaries.py','--profile',profile]]),
    ['python3',['tests/server_boundary_policies.py']],['python3',['examples/apps/dashboard/build.py']],['node',['tests/server_boundaries.mjs']],['python3',['tests/server_functions.py']]
  ]) {
    const result=runCheck(command,argv,{stdio:'inherit'});if(result.error)throw result.error;if(result.status!==0)process.exit(result.status??1);
  }process.exit(0);
}
if(args.length===1&&args[0]==='--boundary-composition-only') {
  for(const[command,argv]of [
    ...['children','loading-error','reveal-error'].map(profile=>['python3',['tests/boundaries.py','--profile',profile]]),
    ['python3',['tests/boundary_variants.py']],['python3',['tests/boundary_edges.py']],
    ['node',['tests/boundaries.mjs']],['python3',['tests/boundaries_cli.py']],['python3',['tests/reveal_cli.py']]
  ]) {
    const result=runCheck(command,argv,{stdio:'inherit'});if(result.error)throw result.error;if(result.status!==0)process.exit(result.status??1);
  }process.exit(0);
}
if(args.length===1&&args[0]==='--nested-reveal-only') {
  for(const[command,argv]of[['python3',['scripts/build-reveal.py']],['python3',['scripts/build-nested-reveal.py']],['python3',['tests/nested_reveal.py']],['node',['tests/nested_reveal.mjs']],['python3',['tests/reveal_cli.py']]]) {
    const result=runCheck(command,argv,{stdio:'inherit'});if(result.error)throw result.error;if(result.status!==0)process.exit(result.status??1);
  }process.exit(0);
}
if(args.length===1&&args[0]==='--reveal-only') {
  for(const[command,argv]of[['python3',['tests/async_timeout.py']],['node',['tests/async_timeout.mjs']],['python3',['tests/reveal_comparison.py']],['node',['tests/reveal_comparison.mjs']],['python3',['tests/reveal.py','--sanitize']],['node',['tests/reveal.mjs']],['python3',['tests/reveal_cli.py']]]) {
    const result=runCheck(command,argv,{stdio:'inherit'});if(result.error)throw result.error;if(result.status!==0)process.exit(result.status??1);
  }process.exit(0);
}
if(args.length===1&&args[0]==='--errored-only') {
  for(const[command,argv]of[['python3',['tests/errored.py','--sanitize']],['node',['tests/errored.mjs']],['python3',['tests/errored_cli.py']]]) {
    const result=runCheck(command,argv,{stdio:'inherit'});if(result.error)throw result.error;if(result.status!==0)process.exit(result.status??1);
  }process.exit(0);
}
if(args.length===1&&args[0]==='--failures-only') {
  for(const[command,argv]of[['python3',['tests/failure_scopes.py','--sanitize']],['node',['tests/failure_scopes.mjs']],['python3',['tests/failure_owners.py','--sanitize']],['node',['tests/failure_owners.mjs']]]) {
    const result=runCheck(command,argv,{stdio:'inherit'});if(result.error)throw result.error;if(result.status!==0)process.exit(result.status??1);
  }process.exit(0);
}
if(args.length===1&&args[0]==='--css-sources-only') {
  const result=runCheck('python3',['tests/css_sources.py'],{stdio:'inherit'});if(result.error)throw result.error;process.exit(result.status??1);
}
if(args.length===1&&args[0]==='--loading-only') {
  for(const[command,argv]of[['python3',['tests/loading.py','--sanitize']],['python3',['tests/loading_cli.py']],['node',['tests/loading.mjs']],['python3',['tests/nested_loading.py','--sanitize']],['node',['tests/nested_loading.mjs']]]) {
    const result=runCheck(command,argv,{stdio:'inherit'});if(result.error)throw result.error;if(result.status!==0)process.exit(result.status??1);
  }process.exit(0);
}
if(args.length===1&&['--source-inputs-only','--diagnostics-only'].includes(args[0])) {
  const files=args[0]==='--diagnostics-only' ? ['tests/diagnostics.py'] : ['tests/source_input_profiles.py','tests/example_profile_build.py','tests/source_input_receipts.py'];
  for(const file of files) {
    const result=runCheck('python3',[file],{stdio:'inherit'});
    if(result.error)throw result.error;
    if(result.status!==0)process.exit(result.status??1);
  }
  process.exit(0);
}
if(args.length===1&&args[0]==='--bootstrap-only') {
  for(const file of ['tests/bootstrap.py','tests/tool_bootstrap_wrappers.py']) {
    const result=runCheck('python3',[file],{stdio:'inherit'});
    if(result.error)throw result.error;
    if(result.status!==0)process.exit(result.status??1);
  }
  process.exit(0);
}
if(args.length===1&&args[0]==='--conditional-children-only') {
  for(const [command,argv] of [['python3',['tests/conditional_children.py','--sanitize']],['python3',['tests/conditional_children_cli.py']],['node',['tests/conditional_children.mjs']]]) {
    const result=runCheck(command,argv,{stdio:'inherit'});if(result.error)throw result.error;if(result.status!==0)process.exit(result.status??1);
  }process.exit(0);
}
if(args.length===1&&args[0]==='--independent-children-only') {
  for(const [command,argv] of [['python3',['tests/independent_children.py','--sanitize']],['node',['tests/independent_children.mjs']]]) {
    const result=runCheck(command,argv,{stdio:'inherit'});if(result.error)throw result.error;if(result.status!==0)process.exit(result.status??1);
  }process.exit(0);
}
if(args.length===1&&args[0]==='--refresh-only') {
  for(const [command,argv] of [['python3',['scripts/build-refresh-async.py']],['node',['tests/refresh_async.mjs']]]) {
    const result=runCheck(command,argv,{stdio:'inherit'});
    if(result.error)throw result.error;
    if(result.status!==0)process.exit(result.status??1);
  }
  process.exit(0);
}
if(args.length===1&&args[0]==='--bool-callbacks-only') {
  for(const [command,argv] of [['python3',['tests/bool_callbacks.py']],['node',['tests/bool_callbacks.mjs']]]) {
    const result=runCheck(command,argv,{stdio:'inherit'});
    if(result.error)throw result.error;
    if(result.status!==0)process.exit(result.status??1);
  }
  process.exit(0);
}
if(args.length===1&&['--checkbox-only','--static-components-only'].includes(args[0])) {
  const group=args[0]==='--checkbox-only' ? [['python3',['tests/checkbox_events.py']],['node',['tests/checkbox_events.mjs']]] : [['python3',['tests/static_async_components.py']],['node',['tests/static_async_components.mjs']]];
  for(const [command,argv] of group){const r=runCheck(command,argv,{stdio:'inherit'});if(r.error)throw r.error;if(r.status!==0)process.exit(r.status??1);}process.exit(0);
}
if(args.length===1&&args[0]==='--flush-scopes-only') {
  for(const [command,argv] of [['python3',['tests/flush_scopes.py']],['node',['tests/flush_scopes.mjs']]]) {const r=runCheck(command,argv,{stdio:'inherit'});if(r.error)throw r.error;if(r.status!==0)process.exit(r.status??1);}process.exit(0);
}
if(args.length===1&&['--callbacks-only','--starter-only','--verification-only'].includes(args[0])) {
  const selected = args[0]==='--callbacks-only'
    ? [['python3',['tests/component_callbacks.py']],['node',['tests/component_callbacks.mjs']]]
    : args[0]==='--starter-only'
      ? [['python3',['tests/starter.py']],['python3',['scripts/check-starter-browser.py']]]
      : [['node',['tests/example_verification_validator.mjs']],['python3',['tests/example_publication.py']],['node',['tests/example_verification.mjs']],['node',['tests/example_publication.mjs']]];
  for(const [cmd,argv] of selected) {const r=runCheck(cmd,argv,{stdio:'inherit'});if(r.error)throw r.error;if(r.status!==0)process.exit(r.status??1);}process.exit(0);
}
if(args.length===1&&args[0]==='--stores-only') {
  for(const[command,argv]of[['python3',['tests/store_updates.py']],['node',['tests/store_updates_runtime.mjs']]]){const result=runCheck(command,argv,{stdio:'inherit'});if(result.error)throw result.error;if(result.status!==0)process.exit(result.status??1);}process.exit(0);
}
if(args.length===1&&args[0]==='--public-copy-only') {
  const result=runCheck('python3',['tests/public_copy.py'],{stdio:'inherit'});if(result.error)throw result.error;process.exit(result.status??1);
}
if(args.length===1&&args[0]==='--site-structure-only') {
  for(const file of ['persistent_docs_navigation','site_structure','features_site','extensions_site','current_site']) {
    const result=runCheck('node',['tests/'+file+'.mjs'],{stdio:'inherit'});if(result.error)throw result.error;if(result.status!==0)process.exit(result.status??1);
  }process.exit(0);
}
if(args.length===1&&args[0]==='--docs-navigation-only') {
  for(const[cmd,argv]of[['python3',['scripts/check-docs-navigation.py']],['node',['tests/docs_navigation.mjs']]]){const result=runCheck(cmd,argv,{stdio:'inherit'});if(result.error)throw result.error;if(result.status!==0)process.exit(result.status??1);}process.exit(0);
}
if(args.length===1&&args[0]==='--history-only') { const r=runCheck('node',['tests/history.mjs'],{stdio:'inherit'});if(r.error)throw r.error;process.exit(r.status??1); }

if(args.length===1&&args[0]==='--docs-only') {
  const result=runCheck('python3',['scripts/check-doc-examples.py'],{stdio:'inherit'});if(result.error)throw result.error;process.exit(result.status??1);
}
if(args.length===1&&args[0]==='--formatter-only') {
  const result=runCheck('python3',['scripts/check-formatter.py'],{stdio:'inherit'});if(result.error)throw result.error;process.exit(result.status??1);
}
if (args.length === 1 && args[0] === '--compiler-only') {
  const result = runCheck('python3', ['tests/goose_compiler.py'], { stdio: 'inherit' });
  if (result.error) throw result.error;
  process.exit(result.status ?? 1);
}
if(args.length===1&&args[0]==='--async-only') {
  for(const[cmd,argv]of[['python3',['tests/async_compiler.py']],['node',['tests/async_compiler.mjs']]]){const result=runCheck(cmd,argv,{stdio:'inherit'});if(result.error)throw result.error;if(result.status!==0)process.exit(result.status??1);}process.exit(0);
}
if(args.length===1&&args[0]==='--record-functions-only') {
  for(const[cmd,argv]of[['python3',['tests/record_functions.py']],['node',['tests/record_functions.mjs']]]){const result=runCheck(cmd,argv,{stdio:'inherit'});if(result.error)throw result.error;if(result.status!==0)process.exit(result.status??1);}process.exit(0);
}
if(args.length===1&&args[0]==='--record-functions-sanitize') {
  const result=runCheck('node',['tests/record_functions.mjs','--sanitize'],{stdio:'inherit',env:{...process.env,ASAN_OPTIONS:'detect_leaks=0:halt_on_error=1',UBSAN_OPTIONS:'halt_on_error=1:print_stacktrace=1'}});if(result.error)throw result.error;process.exit(result.status??1);
}
if(args.length===1&&args[0]==='--server-functions-sanitize') {
  const result=runCheck('node',['tests/server_functions.mjs','--sanitize'],{stdio:'inherit',env:{...process.env,ASAN_OPTIONS:'detect_leaks=0:halt_on_error=1',UBSAN_OPTIONS:'halt_on_error=1:print_stacktrace=1'}});if(result.error)throw result.error;process.exit(result.status??1);
}
if(args.length===1&&args[0]==='--server-functions-only') {
  for(const[cmd,argv]of[['python3',['tests/server_functions.py']],['node',['tests/server_functions.mjs']]]){const result=runCheck(cmd,argv,{stdio:'inherit'});if(result.error)throw result.error;if(result.status!==0)process.exit(result.status??1);}process.exit(0);
}
if(args.length===1&&args[0]==='--async-signals-only') {
  for(const[cmd,argv]of[['python3',['tests/async_signals.py']],['node',['tests/async_signals.mjs']]]){const result=runCheck(cmd,argv,{stdio:'inherit'});if(result.error)throw result.error;if(result.status!==0)process.exit(result.status??1);}process.exit(0);
}
if (args.some(arg => !['--keyed-only', '--site-only', '--regions-only', '--tasks-only', '--streams-only', '--reactor-only', '--reactor-sanitize', '--solid-only', '--solid-sanitize', '--examples-only', '--examples-sanitize'].includes(arg))) {console.error(`Unknown test selector: ${args[0]}. Use one supported focused selector; omit arguments only for the full suite. No tests were run.`);process.exit(2);}
const suites = args.includes('--keyed-only') ? [['node', ['tests/keyed.mjs']]] : args.includes('--site-only') ? [['node', ['tests/site.mjs']]] : args.includes('--regions-only') ? [['node', ['tests/regions.mjs']]] : args.includes('--tasks-only') ? [['node', ['tests/tasks.mjs']]] : args.includes('--streams-only') ? [['node', ['tests/streams.mjs']]] : args.includes('--reactor-sanitize')
  ? [['python3', ['tests/reactor.py', 'build/reactor-asan']]]
  : args.includes('--solid-only') ? [['python3', ['tests/solid_compiler.py']], ['node', ['tests/solid.mjs']]]
  : args.includes('--solid-sanitize') ? [['python3', ['tests/solid_compiler.py']], ['node', ['tests/solid.mjs', 'build/reactor-asan']]]
  : args.includes('--examples-only') ? [['python3', ['tests/solid_compiler.py']], ['node', ['tests/solid_examples.mjs']]]
  : args.includes('--examples-sanitize') ? [['python3', ['tests/solid_compiler.py']], ['node', ['tests/solid_examples.mjs', 'build/reactor-asan']]]
  : args.includes('--reactor-only') ? [['python3', ['tests/reactor.py']]]
  : [['python3', ['tests/wasm_layout.py']], ['python3', ['tests/reactor.py']], ['python3', ['tests/solid_compiler.py']], ['node', ['tests/solid.mjs']], ['node', ['tests/solid_examples.mjs']]];
if (args.length === 0) suites.unshift(['python3',['tests/bootstrap.py']],['python3',['tests/tool_bootstrap_wrappers.py']],['python3',['tests/build_cache.py']],['python3',['tests/starter.py']],['python3',['scripts/check-starter-browser.py']],['python3',['tests/component_callbacks.py']],['node',['tests/component_callbacks.mjs']],['node',['tests/example_verification_validator.mjs']]);
if (args.length === 0) suites.unshift(['python3',['tests/diagnostics.py']],['python3',['tests/source_input_profiles.py']],['python3',['tests/example_profile_build.py']],['python3',['tests/source_input_receipts.py']]);
if (args.length === 0) suites.unshift(['python3', ['tests/doctor.py']], ['python3', ['scripts/check-content.py']], ['python3', ['scripts/check-doc-examples.py']], ['python3', ['scripts/check-formatter.py']], ['python3', ['tests/ports.py']], ['python3', ['tests/goose_compiler.py']], ['python3', ['tests/highlight.py']], ['python3', ['tests/head.py']], ['python3', ['tests/routes.py']]);
if (args.length === 0) suites.push(['python3',['tests/reveal.py','--sanitize']],['node',['tests/reveal.mjs']],['python3',['tests/reveal_cli.py']],['python3',['tests/errored.py','--sanitize']],['node',['tests/errored.mjs']],['python3',['tests/errored_cli.py']],['python3',['tests/conditional_children.py','--sanitize']],['python3',['tests/conditional_children_cli.py']],['node',['tests/conditional_children.mjs']],['python3',['tests/independent_children.py','--sanitize']],['node',['tests/independent_children.mjs']],['python3',['tests/async_cycles.py']],['python3',['tests/checkbox_events.py']],['node',['tests/checkbox_events.mjs']],['python3',['tests/static_async_components.py']],['node',['tests/static_async_components.mjs']]);
if (args.length === 0) suites.push(['python3',['tests/failure_scopes.py','--sanitize']],['node',['tests/failure_scopes.mjs']],['python3',['tests/failure_owners.py','--sanitize']],['node',['tests/failure_owners.mjs']],['python3',['tests/css_sources.py']],['python3',['tests/loading.py','--sanitize']],['python3',['tests/loading_cli.py']],['node',['tests/loading.mjs']],['python3',['tests/nested_loading.py','--sanitize']],['node',['tests/nested_loading.mjs']]);
if (args.length === 0) suites.push(['python3',['tests/flush_scopes.py']],['node',['tests/flush_scopes.mjs']]);
if (args.length === 0) suites.push(['python3',['tests/bool_callbacks.py']],['node',['tests/bool_callbacks.mjs']],['python3',['tests/vscode_downloads.py']]);
if (args.length === 0) suites.push(['python3',['scripts/build-refresh-async.py']],['node',['tests/refresh_async.mjs']]);
if (args.length === 0) suites.push(['node', ['tests/streams.mjs']]);
if (args.length === 0) suites.push(['node', ['tests/tasks.mjs']]);
if (args.length === 0) suites.push(['node', ['tests/regions.mjs']]);
if (args.length === 0) suites.push(['node',['tests/effect_cleanup.mjs']],['python3',['tests/conditional_memo.py']],['node',['tests/string_record_values.mjs']],['node',['tests/fragments.mjs']],['python3',['tests/children_slots.py']],['python3',['tests/route_layouts.py']],['python3',['tests/public_copy.py']],['node',['tests/persistent_docs_navigation.mjs']],['node',['tests/site_structure.mjs']],['node',['tests/features_site.mjs']],['node',['tests/extensions_site.mjs']],['node',['tests/current_site.mjs']],['node', ['tests/site.mjs']], ['python3',['scripts/check-docs-navigation.py']], ['node',['tests/docs_navigation.mjs']], ['node', ['tests/history.mjs']]);
if (args.length === 0) suites.push(['python3', ['tests/async_compiler.py']],['node', ['tests/async_compiler.mjs']]);
if (args.length === 0) suites.push(['python3', ['tests/async_signals.py']],['node', ['tests/async_signals.mjs']]);
if (args.length === 0) suites.push(...addedChecks['--async-constants-only'],...addedChecks['--resident-compiler-only']);
if (args.length === 0) suites.push(...addedChecks['--async-focus-only'],...addedChecks['--async-helpers-only'],...addedChecks['--async-keyboard-only'],...addedChecks['--async-submit-only'],...addedChecks['--async-diagnostics-only']);
if (args.length === 0) suites.push(['python3',['tests/lsp_symbols.py']],['python3',['tests/lsp_formatting.py']]);
if (args.length === 0) suites.push(...addedChecks['--installed-runtime-only'],...addedChecks['--async-diagnostics-site-only']);
if (args.length === 0) suites.push(['python3',['tests/server_functions.py']],['node',['tests/server_functions.mjs']]);
if (args.length === 0) suites.push(['python3',['tests/record_functions.py']],['node',['tests/record_functions.mjs']]);
if (args.length === 0) suites.push(['python3', ['tests/capability_generator.py']],['python3', ['tests/store_updates.py']],['node',['tests/store_updates_runtime.mjs']],['node', ['tests/keyed.mjs']],['node',['tests/example_output.mjs']],['node',['tests/project_examples.mjs']],['node',['tests/todo_capabilities.mjs']],['node',['tests/todo.mjs']]);
if (args.length === 0 || args.some(arg => ['--solid-only', '--solid-sanitize', '--examples-only', '--examples-sanitize'].includes(arg))) suites.push(['node', ['tests/signal_effects.mjs']]);
if (args.length === 0 || args.some(arg => ['--solid-only', '--solid-sanitize', '--examples-only', '--examples-sanitize'].includes(arg))) suites.push(['node', ['tests/reactive_scheduling.mjs']]);
if (args.length === 0) suites.push(['python3',['tests/example_publication.py']],['node',['tests/example_verification.mjs']],['node',['tests/example_publication.mjs']]);
if (args.length === 0) suites.push(['python3',['tests/native_results.py']],['python3',['extensions/db/check_reactor.py']],['python3',['tests/branch_dependencies.py']]);
if(args.length===0)for(const checks of Object.values(addedChecks))suites.push(...checks);
for (const [command, argv] of uniqueChecks(suites)) {
  const result = runCheck(command, argv, { stdio: 'inherit' });
  if (result.error) throw result.error;
  if (result.status !== 0) process.exit(result.status ?? 1);
}
