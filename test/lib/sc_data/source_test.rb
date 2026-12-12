# frozen_string_literal: true

require "test_helper"

class ScData::SourceTest < ActiveSupport::TestCase
  def stub_config(sources:, default: nil)
    Rails.configuration.stubs(:sc_data).returns({sources:, default:}.compact)
  end

  test "reads every source the config declares, in order" do
    stub_config(sources: {live: "1.0.0", ptu: "1.1.0"})

    assert_equal ["1.0.0 (live)", "1.1.0 (ptu)"], ScData::Source.configured.map(&:to_s)
  end

  test "the default is the one the config names" do
    stub_config(sources: {live: "1.0.0", ptu: "1.1.0"}, default: "ptu")

    assert_equal "ptu", ScData::Source.default.environment
  end

  # A config that names no default still has to answer, or every caller breaks.
  test "falls back to the first source when the config names no default" do
    stub_config(sources: {live: "1.0.0", ptu: "1.1.0"})

    assert_equal "live", ScData::Source.default.environment
  end

  test "a default naming a source that is not there falls back too" do
    stub_config(sources: {live: "1.0.0"}, default: "nowhere")

    assert_equal "live", ScData::Source.default.environment
  end

  # Nothing sets a source by default, so every existing caller keeps getting the
  # configured one.
  test "the current source is the default until something says otherwise" do
    stub_config(sources: {live: "1.0.0", ptu: "1.1.0"})

    assert_equal ScData::Source.default, ScData::Source.current
  end

  test ".with puts a source in force and takes it back out" do
    stub_config(sources: {live: "1.0.0", ptu: "1.1.0"})
    ptu = ScData::Source.find("ptu")

    ScData::Source.with(ptu) do
      assert_equal ptu, ScData::Source.current
      assert_equal "1.1.0", ScData::Source.version
    end

    assert_equal "live", ScData::Source.current.environment
  end

  # A job inside a request must not strand the outer value.
  test ".with nests" do
    stub_config(sources: {live: "1.0.0", ptu: "1.1.0"})
    live = ScData::Source.find("live")
    ptu = ScData::Source.find("ptu")

    ScData::Source.with(ptu) do
      ScData::Source.with(live) do
        assert_equal live, ScData::Source.current
      end

      assert_equal ptu, ScData::Source.current, "the outer source came back"
    end
  end

  test ".with puts the source back even when the block raises" do
    stub_config(sources: {live: "1.0.0", ptu: "1.1.0"})

    assert_raises(RuntimeError) do
      ScData::Source.with(ScData::Source.find("ptu")) { raise "boom" }
    end

    assert_equal "live", ScData::Source.current.environment
  end

  # An environment nothing has loaded would answer every question with nothing,
  # so it is not offered rather than served empty.
  test "a source counts as available only once a catalogue carries a build for it" do
    stub_config(sources: {live: "1.0.0", ptu: "1.1.0"})

    assert_empty ScData::Source.available

    create(:equipment, :without_build).builds.create!(environment: "ptu", version: "1.1.0", name: "Rifle")

    assert_equal ["ptu"], ScData::Source.available.map(&:environment)
  end

  test "any of the four catalogues makes a source available" do
    stub_config(sources: {live: "1.0.0"})
    live = ScData::Source.find("live")

    assert_not_predicate live, :loaded?

    create(:model_build, model: create(:model), environment: "live", version: "1.0.0")

    assert_predicate live, :loaded?
  end

  # The config names a build as soon as it is parsed and pushed, and the rows
  # land when the nightly load runs -- so a bump sits ahead of its data for up
  # to a day. Read strictly that window has every catalogue empty and this
  # switch offering nothing at all, which reads as broken where one patch behind
  # reads as slightly stale.
  test "a configured build with no rows yet is served as the patch behind it" do
    stub_config(sources: {live: "1.0.0"})
    create(:model_build, model: create(:model), environment: "live", version: "0.9.0")

    assert_equal ["0.9.0"], ScData::Source.available.map(&:version)
  end

  test "the newest recorded build is the one served" do
    stub_config(sources: {live: "1.0.0"})
    model = create(:model)
    create(:model_build, model:, environment: "live", version: "0.8.0")
    create(:model_build, model:, environment: "live", version: "0.9.0")

    assert_equal "0.9.0", ScData::Source.find("live").served.version
  end

  # A live bump must never be answered from the preview channel: those are
  # different games, and silently serving one as the other is worse than serving
  # nothing.
  test "the fallback never crosses environments" do
    stub_config(sources: {live: "1.0.0"})
    create(:model_build, model: create(:model), environment: "ptu", version: "0.9.0")

    assert_equal "1.0.0", ScData::Source.find("live").served.version
    assert_empty ScData::Source.available
  end

  # `available` hands back served sources, so a flag compared against the
  # configured version matches nothing while a build waits for its load -- and
  # the switch, which finds its default by that flag, disappears.
  test "the served build of the default environment is the one flagged default" do
    stub_config(sources: {live: "1.0.0"})
    create(:model_build, model: create(:model), environment: "live", version: "0.9.0")

    assert ScData::Source.available.sole.default?
  end

  # `loaded?` is true when *any* catalogue carries the build, which is right for
  # the switch and wrong for a list: the blueprint export is newer than the
  # rest, so a build every other catalogue has can carry no blueprint rows at
  # all, and resolving to it would empty that one list while the others filled.
  test "each catalogue is served a build it actually has rows for" do
    stub_config(sources: {live: "2.0.0"})
    model = create(:model)
    create(:model_build, model:, environment: "live", version: "2.0.0")
    create(:component_build, component: create(:component, :without_build),
      environment: "live", version: "1.0.0")

    source = ScData::Source.find("live")

    assert_equal "2.0.0", source.served_for(ModelBuild).version
    assert_equal "1.0.0", source.served_for(ComponentBuild).version,
      "components have no rows at 2.0.0 and must not be pointed at it"
  end

  test "a catalogue with no rows anywhere is handed back the build it was given" do
    stub_config(sources: {live: "2.0.0"})
    create(:model_build, model: create(:model), environment: "live", version: "2.0.0")

    assert_equal "2.0.0", ScData::Source.find("live").served_for(BlueprintBuild).version
  end

  test "a source nothing has ever been loaded for is still not offered" do
    stub_config(sources: {live: "1.0.0"})

    assert_empty ScData::Source.available
  end

  # A finished ptu cycle leaves its tree in place while live moves past it, so
  # the config still names a ptu build long after it stopped being the newer one.
  test "a source behind the default is not offered" do
    stub_config(sources: {live: "4.10.0-live.12519617", ptu: "4.10.0-ptu.12490000"}, default: "live")
    create(:model_build, model: create(:model), environment: "live", version: "4.10.0-live.12519617")
    create(:model_build, model: create(:model), environment: "ptu", version: "4.10.0-ptu.12490000")

    assert_equal ["live"], ScData::Source.available.map(&:environment)
  end

  test "a source ahead of the default is offered" do
    stub_config(sources: {live: "4.9.0-live.12344265", ptu: "4.10.0-ptu.12600000"}, default: "live")
    create(:model_build, model: create(:model), environment: "live", version: "4.9.0-live.12344265")
    create(:model_build, model: create(:model), environment: "ptu", version: "4.10.0-ptu.12600000")

    assert_equal ["live", "ptu"], ScData::Source.available.map(&:environment)
  end

  # Same version on both sides is the moment live catches up: only the build id
  # separates them, and it has to be what decides.
  test "the build id decides when the versions match" do
    stub_config(sources: {live: "4.10.0-live.12519617", ptu: "4.10.0-ptu.12600000"}, default: "live")
    create(:model_build, model: create(:model), environment: "live", version: "4.10.0-live.12519617")
    create(:model_build, model: create(:model), environment: "ptu", version: "4.10.0-ptu.12600000")

    assert_equal ["live", "ptu"], ScData::Source.available.map(&:environment)
  end

  # The default is what everything else is measured against, so it is offered on
  # its own terms -- otherwise a config whose default is the older build would
  # offer nothing at all.
  test "the default is offered even when another source is ahead of it" do
    stub_config(sources: {live: "4.9.0-live.12344265", ptu: "4.10.0-ptu.12600000"}, default: "live")
    create(:model_build, model: create(:model), environment: "live", version: "4.9.0-live.12344265")

    assert_equal ["live"], ScData::Source.available.map(&:environment)
  end

  test "knows whether it is the default" do
    stub_config(sources: {live: "1.0.0", ptu: "1.1.0"}, default: "live")

    assert_predicate ScData::Source.find("live"), :default?
    assert_not_predicate ScData::Source.find("ptu"), :default?
  end

  # --- Retention --------------------------------------------------------------

  # Live carries history a reader may cite; a preview is only ever asked what it
  # has that live does not, and what changed since the last preview.
  test "live keeps more builds than ptu" do
    assert_equal 3, ScData::Source.builds_retained("live")
    assert_equal 2, ScData::Source.builds_retained("ptu")
  end

  # A pruned build row cannot be recovered, so an environment this policy has
  # not considered keeps the larger number rather than the smaller.
  test "an environment the policy does not name keeps the larger number" do
    assert_equal 3, ScData::Source.builds_retained("eptu")
  end

  test "the environment may be named as a symbol" do
    assert_equal 2, ScData::Source.builds_retained(:ptu)
  end
  # A cached fragment names the source so two environments cannot share an
  # entry, and `ActiveSupport::Cache` reads that off the object itself.
  test "two environments never stamp a cache key the same way" do
    live = ScData::Source.new(environment: "live", version: "1.0.0")
    ptu = ScData::Source.new(environment: "ptu", version: "1.0.0")

    assert_not_equal live.cache_key, ptu.cache_key
  end

  # The version is in the stamp because a load will stop touching the record's
  # own row once the dual-held columns are gone, and `cache_version` with it.
  test "a new build of the same environment stamps differently" do
    before = ScData::Source.new(environment: "live", version: "1.0.0")
    after = ScData::Source.new(environment: "live", version: "1.1.0")

    assert_not_equal before.cache_key, after.cache_key
  end

  test "the stamp is what a cache key array expands to" do
    source = ScData::Source.new(environment: "ptu", version: "1.1.0")

    assert_includes ActiveSupport::Cache.expand_cache_key([source]), source.cache_key
  end
end
