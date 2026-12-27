# Review rules

## Always check

- A bug fix removes the cause, not one way to trigger it. Example: ignoring
  double clicks hid a list that moved under the pointer; slow clicks still failed.
- Selecting a tab also moves the focus and marks the tab as seen. Code that
  selects one on the way to another must not do either to the wrong tab.
