defmodule SpaceNovaWeb.PageControllerTest do
  use SpaceNovaWeb.ConnCase

  test "GET / introduces SpaceNova and exposes pilot actions", %{conn: conn} do
    conn = get(conn, ~p"/")
    html = html_response(conn, 200)
    document = LazyHTML.from_document(html)

    assert html =~ "SpaceNova"
    assert html =~ "Space exploration"
    assert html =~ "YOUR SKILLS. YOUR TECHNOLOGY. YOUR FRONTIER."
    assert Enum.count(LazyHTML.query(document, "#nova-game-direction-link[href='/game-direction']")) == 1
    assert Enum.count(LazyHTML.query(document, "#landing-page.nova-title-screen")) == 1
    assert Enum.count(LazyHTML.query(document, "#nova-title")) == 1

    assert Enum.count(
             LazyHTML.query(
               document,
               "#primary-launch-link[href='https://github.com/bushman77/SpaceNova/releases/latest']"
             )
           ) == 1

    assert html =~ "Download desktop client"
    assert html =~ "Desktop client · Live multiplayer"
    assert Enum.count(LazyHTML.query(document, "a[href='/play']")) == 0
    assert Enum.count(LazyHTML.query(document, "#launch-client-link")) == 0
    assert Enum.count(LazyHTML.query(document, "a[href='/login']")) == 1

    assert Enum.count(
             LazyHTML.query(
               document,
               "#nova-settings-toggle[popovertarget='nova-settings-panel']"
             )
           ) == 1

    assert Enum.count(LazyHTML.query(document, "#nova-settings-panel[popover='auto']")) == 1
    assert Enum.count(LazyHTML.query(document, "#nova-network-settings summary")) == 1
    assert Enum.count(LazyHTML.query(document, "#nova-network-test")) == 1
    assert Enum.count(LazyHTML.query(document, "#nova-network-status[role='status']")) == 1
    assert Enum.count(LazyHTML.query(document, "#hero-register-link[href='/register']")) == 1
    assert Enum.count(LazyHTML.query(document, "a[href='/forgot-password']")) == 1
    assert Enum.count(LazyHTML.query(document, "a[href='/register/resend']")) == 1
    assert Enum.count(LazyHTML.query(document, "#nova-equipment-link")) == 0
    assert Enum.count(LazyHTML.query(document, "#nova-logout-link")) == 0
  end

  test "GET /game-direction explains planned mechanics without claiming availability", %{conn: conn} do
    html = conn |> get(~p"/game-direction") |> html_response(200)
    document = LazyHTML.from_document(html)

    assert Enum.count(LazyHTML.query(document, "#game-direction")) == 1
    assert Enum.count(LazyHTML.query(document, "#direction-status")) == 1
    assert html =~ "planned game direction"
    assert html =~ "Skill trees"
    assert html =~ "Technology trees"
    assert Enum.count(LazyHTML.query(document, "#technology-graph")) == 1
    assert Enum.count(LazyHTML.query(document, "#research-graph-caption")) == 1
    assert html =~ "Experimental reactor research"
    assert html =~ "Requires precision electronics, exotic alloy processing and advanced energy storage."
    assert html =~ "not finalized game content"
    assert html =~ "Laboratory analysis"
    assert Enum.count(LazyHTML.query(document, "#quest-achievement-graph")) == 1
    assert Enum.count(LazyHTML.query(document, "#quest-graph-caption")) == 1
    assert html =~ "Main campaign and side quests"
    assert html =~ "Research expeditions and contracts"
    assert html =~ "not general XP"
    assert html =~ "not a list of currently available quests or rewards."
    assert html =~ "no offline mining"
    assert html =~ "Repairing or manufacturing that suit requires"
    assert html =~ "Neither a space-based nor a planetary starting scenario has been finalized."
    assert html =~ "SunRacer"
    assert Enum.count(LazyHTML.query(document, "a[href='/']")) >= 1
  end
end
