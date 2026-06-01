from __future__ import annotations

from typing import Annotated

from pydantic import Field


IdentifierText = Annotated[
    str,
    Field(
        min_length=1,
        max_length=160,
        pattern=r"^[A-Za-z0-9][A-Za-z0-9_.:\-]{0,159}$",
    ),
]

UserId = IdentifierText
LibraryId = IdentifierText
MobileGroupId = IdentifierText
CardKey = IdentifierText
