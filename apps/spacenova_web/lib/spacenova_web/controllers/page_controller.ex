defmodule SpaceNovaWeb.PageController do
  use SpaceNovaWeb, :controller

  def home(conn, _params) do
    render(conn, :home, page_title: "SpaceNova", spacenova_home: true)
  end

  def game_direction(conn, _params) do
    render(conn, :game_direction, page_title: "Game direction")
  end
end
